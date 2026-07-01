#!/usr/bin/env bash
PROJECT_DIR="$PWD"

if [ -f "$PROJECT_DIR/opencode/secrets.env" ]; then
  source "$PROJECT_DIR/opencode/secrets.env"
else
  echo "ERROR: secrets.env not found at $PROJECT_DIR/opencode/secrets.env" >&2
  exit 1
fi

if [ -f "$PROJECT_DIR/opencode/proxy.env" ]; then
  source "$PROJECT_DIR/opencode/proxy.env"
else
  echo "ERROR: proxy.env not found at $PROJECT_DIR/opencode/proxy.env" >&2
  exit 1
fi

if [ -f "$PROJECT_DIR/opencode/mounts.env" ]; then
  source "$PROJECT_DIR/opencode/mounts.env"
else
  echo "ERROR: mounts.env not found at $PROJECT_DIR/opencode/mounts.env" >&2
  exit 1
fi

BIND_ARGS=()
for entry in "${MOUNTS[@]}"; do
  if [[ "$entry" == *:* ]]; then
    host="${entry%%:*}"
    sandbox="${entry#*:}"
  else
    host="$entry"
    sandbox="$entry"
  fi
  BIND_ARGS+=(--bind "$host" "$sandbox")
done

OP_UID=$(id -u)
OP_GID=$(id -g)

OP_PASSWD=$(mktemp)
cat > "$OP_PASSWD" <<EOF
root:x:0:0:root:/root:/bin/bash
opencode-user:x:$OP_UID:$OP_GID:OpenCode Sandbox User:$HOME:/bin/bash
EOF

OP_GROUP=$(mktemp)
cat > "$OP_GROUP" <<EOF
root:x:0:
opencode-user:x:$OP_GID:
EOF

exec bwrap \
   --ro-bind /usr /usr \
   --ro-bind /lib /lib \
   --ro-bind /lib64 /lib64 \
   --ro-bind /bin /bin \
   --ro-bind /etc/resolv.conf /etc/resolv.conf \
   --ro-bind /etc/hosts /etc/hosts \
   --ro-bind /etc/ssl /etc/ssl \
   --ro-bind /etc/ca-certificates /etc/ca-certificates \
   --ro-bind /etc/ld.so.cache /etc/ld.so.cache \
   --ro-bind /etc/ld.so.conf /etc/ld.so.conf \
   --ro-bind /etc/ld.so.conf.d /etc/ld.so.conf.d \
   $( [ -f "$HOME/.gitconfig" ] && echo "--ro-bind $HOME/.gitconfig $HOME/.gitconfig") \
   --bind "$PROJECT_DIR" "$PROJECT_DIR" \
   --bind "$HOME/.local/share/opencode" "$HOME/.local/share/opencode" \
   --bind "$HOME/.local/state/opencode" "$HOME/.local/state/opencode" \
   --bind "$HOME/.config/opencode" "$HOME/.config/opencode" \
   --bind "$HOME/.cache/opencode" "$HOME/.cache/opencode" \
   --ro-bind "$HOME/.nvm" "$HOME/.nvm" \
   --tmpfs /tmp \
   --proc /proc \
   --dev /dev \
   --unshare-all \
   --share-net \
   --die-with-parent \
    --hostname opencode-sandbox \
    --ro-bind "$PROJECT_DIR/opencode/sandbox/bashrc" "$HOME/.bashrc" \
    --ro-bind "$PROJECT_DIR/opencode/sandbox/bash_profile" "$HOME/.bash_profile" \
    --ro-bind "$OP_PASSWD" /etc/passwd \
    --ro-bind "$OP_GROUP" /etc/group \
    --setenv USER opencode-user \
    --setenv OPENCODE_SERVER_USERNAME "$OPENCODE_SERVER_USERNAME" \
    --setenv OPENCODE_SERVER_PASSWORD "$OPENCODE_SERVER_PASSWORD" \
    $( [ -n "$HTTPS_PROXY" ] && echo "--setenv HTTPS_PROXY $HTTPS_PROXY") \
    $( [ -n "$HTTP_PROXY" ] && echo "--setenv HTTP_PROXY $HTTP_PROXY") \
    $( [ -n "$NO_PROXY" ] && echo "--setenv NO_PROXY $NO_PROXY") \
    $( [ -n "$NODE_EXTRA_CA_CERTS" ] && echo "--setenv NODE_EXTRA_CA_CERTS $NODE_EXTRA_CA_CERTS") \
   --chdir "$PROJECT_DIR" \
    "${BIND_ARGS[@]}" \
    opencode web --hostname 0.0.0.0 --port 14300
