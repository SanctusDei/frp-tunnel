# 由 deploy.sh 加载。
# 普通部署只补齐空项，不执行 .env 中的内容。
[[ ! -L .env && ( ! -e .env || -f .env ) ]] || fail "请使用普通文件作为 .env"
if [[ $action == up || $action == config ]]; then
  umask 077
  fields=(FRP_TOKEN)
  if [[ $1 == client ]]; then fields=(FRP_SERVER FRP_TOKEN DEMO_HOST); fi
  source_file=.env
  [[ -f .env ]] || source_file=/dev/null
  tmp=$(mktemp .env.XXXXXX)
  trap 'rm -f -- "$tmp" "$tmp.new"' EXIT
  cat "$source_file" > "$tmp"
  changed=0
  for key in "${fields[@]}"; do
    pattern="^[[:space:]]*(export[[:space:]]+)?${key}[[:space:]]*="
    populated=0
    if grep -Eq "$pattern" "$tmp" &&
       ! grep -Eq "${pattern}[[:space:]]*(\"\"|'')?[[:space:]]*(#.*)?$" "$tmp"; then
      populated=1
    fi
    value=${!key:-}
    if [[ $action == config && $key != DEMO_HOST ]]; then
      value=
      hint=必填
      if (( populated )); then hint=回车保留原值; fi
      if [[ $key == FRP_SERVER ]]; then
        read -rp "ECS 地址（IP 或域名，$hint）：" value || fail "已取消配置"
      else
        read -rsp "服务端 Token（$hint）：" value || fail "已取消配置"
        echo
      fi
      if [[ -z $value ]]; then
        (( populated )) && continue
        fail "$key 不能为空"
      fi
    elif (( populated )); then
      continue
    fi
    case $key in
      FRP_SERVER)
        if [[ -z $value ]]; then
          read -rp 'ECS 地址（IP 或域名）：' value || fail "请提供 FRP_SERVER"
        fi ;;
      DEMO_HOST) value=${value:-host.docker.internal} ;;
      FRP_TOKEN)
        if [[ -z $value && $1 == server ]]; then
          value=$(openssl rand -hex 32) || fail "请安装 OpenSSL 或提供 FRP_TOKEN"
        elif [[ -z $value ]]; then
          read -rsp '服务端 Token：' value || fail "请提供 FRP_TOKEN"
          echo
        fi ;;
    esac
    if [[ $key == FRP_TOKEN ]]; then
      [[ $value =~ ^[a-zA-Z0-9_+=./-]+$ ]] || fail "Token 为空或含特殊字符，请手动配置 .env"
    else
      [[ $value =~ ^[a-zA-Z0-9._-]+$ ]] || fail "地址请填写 IPv4 或主机名，不含协议和端口"
    fi
    if grep -Eq "$pattern" "$tmp"; then
      [[ $(grep -Ec "$pattern" "$tmp") == 1 ]] || fail "请检查 .env 中重复的 $key"
      VALUE="$value" awk -v re="$pattern" -v key="$key" '
        $0 ~ re { print key "=" ENVIRON["VALUE"]; next }
        { print }
      ' "$tmp" > "$tmp.new"
      mv "$tmp.new" "$tmp"
    else
      printf '\n%s=%s\n' "$key" "$value" >> "$tmp"
    fi
    changed=1
  done
  if [[ $action == config ]]; then
    if (( ! changed )); then
      echo "配置未变更，跳过重启。"
      exit 0
    fi
    env_file=$tmp
  elif (( changed )); then
    mv "$tmp" .env
    echo "已补齐 $1/.env，请妥善保管。"
  fi
elif [[ ! -f .env ]]; then
  fail "尚未配置，请先运行 ./deploy.sh $1"
fi
