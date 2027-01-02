# 由 deploy.sh 加载。
uv_bin="$root/.tools/uv/bin/uv"
if [[ ! -x $uv_bin ]]; then uv_bin=$(command -v uv || true); fi

run_python() {
  cd -- "$root"
  if [[ -n $uv_bin ]]; then
    export UV_PROJECT_ENVIRONMENT="$root/.venv"
    export UV_CACHE_DIR="${UV_CACHE_DIR:-$root/.tools/cache}"
    exec "$uv_bin" run --project "$root" --locked python "$@"
  fi
  python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null ||
    fail "需要 Python 3.11+ 或 uv，请运行 ./deploy.sh env setup"
  exec python3 "$@"
}

manage_env() {
  [[ $# -le 1 ]] || fail "用法：$0 env [setup|status|test]"
  case ${1:-status} in
    setup)
      if [[ -z $uv_bin ]]; then
        python3 -m pip install --target "$root/.tools/uv" 'uv==0.14.0' ||
          fail "无法在项目内安装 uv，请安装 uv 后重试"
        uv_bin="$root/.tools/uv/bin/uv"
      fi
      "$uv_bin" --version
      run_python -c 'import sys; print("环境已就绪", sys.executable, sys.version.split()[0])'
      ;;
    test) run_python -m unittest discover -s tests -v ;;
    status)
      if [[ -n $uv_bin ]]; then
        "$uv_bin" --version
        echo "工具路径 $uv_bin"
        if [[ -x "$root/.venv/bin/python" ]]; then
          "$root/.venv/bin/python" -c 'import sys; print(sys.executable, sys.version.split()[0])'
        else
          echo "尚未创建 .venv，首次运行 Python 命令时自动创建"
        fi
      else
        echo "未找到 uv，使用系统 Python。可运行 ./deploy.sh env setup"
        python3 --version
      fi ;;
    help|-h|--help) echo "用法：$0 env [setup|status|test]" ;;
    *) fail "用法：$0 env [setup|status|test]" ;;
  esac
}
