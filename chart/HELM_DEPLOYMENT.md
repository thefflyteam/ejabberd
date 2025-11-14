# ejabberd HA Deployment Notes

This summarizes the final, working procedure used to deploy the chart into the
provided kind cluster and validate high availability.

## 1. Prepare values

Create `local-values.yaml` with the overrides below (adjust hostnames, NodePorts
and cert names as needed):

```yaml
hosts:
  - xmpp.local

certFiles:
  secretName:
    - ejabberd-local-cert

service:
  type: NodePort

securityContext:
  capabilities:
    drop:
      - ALL
  readOnlyRootFilesystem: true
  runAsNonRoot: true
  runAsUser: 9000
  seccompProfile:
    type: Unconfined

listen:
  c2s:
    nodePort: 31222
    options:
      ip: "0.0.0.0"
      module: ejabberd_c2s
  https:
    nodePort: 31443
    options:
      ip: "0.0.0.0"
      module: ejabberd_http
      tls: true
      request_handlers: {}
  s2s:
    expose: false
  stun:
    enabled: false
```

The `Unconfined` seccomp profile is required so BusyBox utilities (nslookup)
inside the entrypoint script can spawn threads in the kind environment.

## 2. Create namespace and TLS secret

```bash
kubectl create namespace ejabberd

tmpdir=$(mktemp -d)
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -subj "/CN=xmpp.local" \
  -keyout "$tmpdir/key.pem" \
  -out "$tmpdir/cert.pem"
cat "$tmpdir/key.pem" "$tmpdir/cert.pem" > "$tmpdir/ejabberd.pem"

kubectl -n ejabberd create secret generic ejabberd-local-cert \
  --from-file=ejabberd.pem="$tmpdir/ejabberd.pem"
```

Replace the OpenSSL block with the process that generates your production
certificate bundle.

## 3. Install/upgrade the release

```bash
helm upgrade --install ejabberd chart/charts/ejabberd \
  -n ejabberd \
  -f local-values.yaml
```

## 4. Verify HA status

```bash
kubectl -n ejabberd rollout status statefulset/ejabberd
kubectl -n ejabberd get pods
kubectl -n ejabberd exec ejabberd-0 -- ejabberdctl status
kubectl -n ejabberd exec ejabberd-0 -- ejabberdctl list_cluster
```

You can register a test user to confirm auth works:

```bash
kubectl -n ejabberd exec ejabberd-0 -- \
  ejabberdctl register demo xmpp.local demoPass123
```

## 5. Accessing services locally

kind on macOS does not automatically expose NodePorts to the host, so use
port-forwarding when testing from the workstation:

```bash
# Client-to-server (5222)
kubectl -n ejabberd port-forward svc/ejabberd 40222:5222

# HTTPS listener (5443)
kubectl -n ejabberd port-forward svc/ejabberd 40443:5443
```

Once port-forwarded, clients can reach `xmpp.local` at `127.0.0.1:40222` or
`127.0.0.1:40443`. In environments where NodePorts are reachable, connect
directly to the mapped ports (31222/31443) on the Kubernetes worker nodes.
