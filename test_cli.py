import shutil
import subprocess
import tempfile
import tomllib
import unittest
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path


class ConfigCLI(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        for script in ("deploy.sh", "ports.py", "proxy.py", "test_tunnel.py"):
            shutil.copy(Path(__file__).with_name(script), self.root)
        self.server = self.root / "server/config/frps.toml"
        self.server.parent.mkdir(parents=True)
        self.server.write_text('bindPort = 7000\nallowPorts = [{ single = 80 }]\nlog.to = "console"\n')
        (self.root / "client/config/proxies").mkdir(parents=True)
        (self.root / "client/config/frpc.toml").touch()

    def cli(self, command, success=True):
        result = subprocess.run(["./deploy.sh", *command.split()], cwd=self.root,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return result.stdout

    def test_help(self):
        overview = self.cli("help")
        self.assertIn("client add", overview)
        self.assertIn("server add", overview)
        self.assertEqual(self.cli(""), overview)
        for flag in ("help", "-h", "--help"):
            self.assertEqual(self.cli(flag), overview)
            client = self.cli("client " + flag)
            server = self.cli("server " + flag)
            self.assertIn("client add", client)
            self.assertNotIn("server add", client)
            self.assertIn("server add", server)
            self.assertNotIn("client add", server)
        self.assertIn("--apply", self.cli("client add --help"))

    def test_existing_http(self):
        class Handler(BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200 if self.path == "/health" else 404)
                self.end_headers()
                self.wfile.write(self.server.body)

            def log_message(self, *args):
                pass

        def serve():
            server = HTTPServer(("127.0.0.1", 0), Handler)
            server.body = b"healthy"
            self.addCleanup(server.server_close)
            self.addCleanup(server.shutdown)
            threading.Thread(target=server.serve_forever, args=(0.05,), daemon=True).start()
            return server

        local, remote = serve(), serve()
        self.cli(f"server add {remote.server_port}")
        self.cli(f"client add web {local.server_port} {remote.server_port}")
        command = "client test web --bind 127.0.0.1 --server 127.0.0.1 --http /health"
        self.assertIn("PASS", self.cli(command))
        remote.body = b"another service"
        self.cli(command, False)
        report = self.cli(command.replace("/health", "/missing"), False)
        self.assertEqual(report.count("HTTP 404"), 2)
        self.assertIn("公网入口", report)
        self.cli("client test web --local --http /missing", False)
        self.cli("client test unknown --local", False)

    def test_mapping(self):
        self.cli("client add web 3000 8080", False)
        self.cli("server add port 8080")
        self.cli("client add web 3000 8080")
        self.assertIn("8080", self.cli("client list"))
        self.assertIn("web.toml", self.cli("client info web"))
        self.assertIn("3000", self.cli("client info"))
        self.cli("client remove web")
        self.cli("client info web", False)

    def test_update_by_name(self):
        self.cli("server add 18000-18002")
        self.cli("client add web 3000")
        folder = self.root / "client/config/proxies"
        original = folder / "web.toml"
        path = original.rename(folder / "custom.toml")
        source = path.read_text().replace("DEMO_HOST", "CUSTOM_HOST").replace("3000", "3000 # local")
        source += "transport.useEncryption = true\n"
        path.write_text(source)
        self.cli("client add web 3001")
        self.assertFalse(original.exists())
        self.assertEqual(path.read_text(), source.replace("3000", "3001"))
        self.cli("client add web 3000 18001")
        expected = source.replace("18000", "18001")
        self.assertEqual(path.read_text(), expected)
        self.cli("client add other 4000 18000")
        self.cli("client add web 3002 18000", False)
        self.cli("client add web 3002 65535", False)
        original.write_text(source)
        self.cli("client add web 3002", False)
        self.assertEqual(path.read_text(), expected)
        self.assertEqual(original.read_text(), source)

    def test_ranges(self):
        self.cli("server add 9000-9005 9004-9009 9010")
        self.assertIn("9000-9010", self.cli("server list"))
        self.cli("server remove port 9005")
        self.assertIn("9000-9004, 9006-9010", self.cli("server list"))
        self.assertIn("不允许", self.cli("server info 9005"))
        self.assertEqual(tomllib.loads(self.server.read_text())["log"]["to"], "console")

    def test_no_write(self):
        before = self.server.read_bytes()
        for command in ("remove 80", "add 0", "add 65536", "add 90-81"):
            self.cli("server " + command, False)
        self.cli("server add 80 --apply")
        self.assertEqual(self.server.read_bytes(), before)
