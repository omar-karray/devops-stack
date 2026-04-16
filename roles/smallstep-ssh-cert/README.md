# Smallstep SSH Certificate Role

Ansible role to request and manage SSH certificates from Smallstep CA for automated deployments.

## Description

This role requests short-lived SSH certificates from a Smallstep CA instance, enabling secure, certificate-based SSH authentication without static keys.

## Requirements

- Smallstep CA running and accessible
- Smallstep CLI (`step`) installed on the control node
- Network connectivity to Smallstep CA

## Role Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `step_ca_url` | `http://step-ca:9000` | Smallstep CA URL |
| `step_ca_provisioner` | `ACME` | CA provisioner name |
| `cert_ttl` | `30m` | Certificate validity period |
| `cert_principal` | `root` | SSH username (principal) |
| `cert_key_path` | `/tmp/deploy_key` | Private key path |
| `cert_path` | `/tmp/deploy_cert` | Certificate path |
| `cert_type` | `host` | Certificate type (host/user) |
| `cert_additional_principals` | `[]` | Additional principals |
| `cert_force_regen` | `false` | Force regeneration |

## Dependencies

None.

## Example Playbook

### Basic Usage

```yaml
- name: Deploy to staging with SSH certificate
  hosts: staging-servers
  
  pre_tasks:
    - name: Get SSH certificate
      include_role:
        name: smallstep-ssh-cert
      vars:
        cert_ttl: "30m"
        cert_principal: "root"
  
  tasks:
    # Your deployment tasks here
    - name: Pull latest code
      git: ...
```

### Custom Configuration

```yaml
- name: Deploy with custom certificate settings
  hosts: production-servers
  
  pre_tasks:
    - name: Get SSH certificate with custom settings
      include_role:
        name: smallstep-ssh-cert
      vars:
        cert_ttl: "1h"
        cert_principal: "deploy"
        cert_additional_principals:
          - "ubuntu"
          - "admin"
        cert_key_path: "/tmp/prod_key"
        cert_path: "/tmp/prod_cert"
```

### Multiple Servers

```yaml
- name: Deploy to multiple staging environments
  hosts: all-staging
  
  pre_tasks:
    - name: Get SSH certificate
      include_role:
        name: smallstep-ssh-cert
      vars:
        cert_ttl: "15m"
      delegate_to: localhost
      run_once: true
  
  tasks:
    # Certificate is reused for all hosts
    - name: Deploy application
      ...
```

## Certificate Lifecycle

1. **Request**: Role requests certificate from Smallstep CA
2. **Issue**: CA issues certificate with specified TTL
3. **Use**: Certificate used for SSH authentication
4. **Expire**: Certificate expires automatically (no cleanup needed)

## Security Benefits

- ✅ **No static keys** - Certificates generated per-deployment
- ✅ **Auto-expiry** - Certificates expire after TTL
- ✅ **Audit trail** - Full logging in Smallstep CA
- ✅ **Short-lived** - Minimal attack window (5-60 minutes)
- ✅ **Principle of least privilege** - Per-deployment credentials

## Troubleshooting

### Certificate Request Fails

```yaml
Error: Failed to request certificate from CA
```

**Solution:** Check CA connectivity:
```bash
curl http://step-ca:9000/health
docker logs step-ca
```

### SSH Connection Fails

```yaml
Error: Permission denied (publickey)
```

**Solution:** Verify staging server trusts CA:
```bash
grep TrustedUserCAKeys /etc/ssh/sshd_config
cat /etc/ssh/ca-ssh.pub
```

### CLI Not Found

```yaml
Error: step CLI not installed
```

**Solution:** Install or mount Smallstep CLI:
```bash
# Install
curl -1sLf 'https://dl.cloudsmith.io/public/smallstep/step-cli/setup.deb.sh' | sudo bash
sudo apt-get install -y step-cli

# Or mount in Docker
volumes:
  - /usr/bin/step:/usr/bin/step:ro
```

## License

MIT

## Author

DevOps Team
