# Web Hosting Deployment with Ansible

This Ansible playbook deploys various web hosting software (Nginx, Apache, Caddy, Lighttpd) on VPS servers with customizable SSL/TLS configuration and automated certificate management.

## Features

- **Multiple Web Servers**: Support for Nginx, Apache, Caddy, and Lighttpd
- **SSL/TLS Support**: Automated certificate management with Let's Encrypt, Cloudflare, or custom certificates
- **Per-Host Configuration**: Customize web server type, SSL settings, and domains per VPS
- **Secure SSH**: Configurable SSH keys and ports via Ansible Vault
- **Firewall Configuration**: Automatic firewall setup (UFW/firewalld)
- **Security Headers**: Modern security headers and SSL configurations

## Directory Structure

```
ansible-webhost-deployment/
├── playbook.yml              # Main playbook
├── ansible.cfg               # Ansible configuration
├── vault.yml                 # Encrypted secrets (create with ansible-vault)
├── inventory/
│   └── hosts.yml             # Inventory with host-specific variables
├── templates/
│   ├── nginx.conf.j2         # Nginx configuration template
│   ├── apache.conf.j2        # Apache configuration template
│   ├── Caddyfile.j2          # Caddy configuration template
│   ├── lighttpd.conf.j2      # Lighttpd configuration template
│   └── index.html.j2         # Sample index page template
└── README.md                 # This file
```

## Initial Setup

### 1. Create Vault Password File

```bash
echo "your_vault_password" > .vault_pass
chmod 600 .vault_pass
```

### 2. Create and Configure Vault

```bash
# Create the vault file
ansible-vault create vault.yml

# Add your configuration (use the template provided)
# Edit existing vault
ansible-vault edit vault.yml
```

**Vault Configuration Example:**
```yaml
---
vault_ssh_user: "root"
vault_ssh_private_key_file: "/home/user/.ssh/id_rsa"
vault_ssh_port: "2222"
vault_admin_email: "admin@yourdomain.com"
vault_cloudflare_api_token: "your_token_here"  # Optional
```

### 3. Configure Inventory

Edit `inventory/hosts.yml` to match your servers:

```yaml
all:
  children:
    webservers:
      hosts:
        web1.example.com:
          ansible_host: 192.168.1.10
          webserver_type: nginx
          use_ssl: true
          cert_manager: letsencrypt
          domain_name: web1.example.com
        web2.example.com:
          ansible_host: 192.168.1.11
          webserver_type: caddy
          use_ssl: true
          cert_manager: caddy_auto
          domain_name: web2.example.com
      vars:
        ansible_user: "{{ vault_ssh_user }}"
        ansible_ssh_private_key_file: "{{ vault_ssh_private_key_file }}"
        ansible_port: "{{ vault_ssh_port }}"
```

## Configuration Options

### Per-Host Variables

| Variable | Options | Description |
|----------|---------|-------------|
| `webserver_type` | `nginx`, `apache`, `caddy`, `lighttpd` | Web server to install |
| `use_ssl` | `true`, `false` | Enable SSL/HTTPS |
| `cert_manager` | `letsencrypt`, `cloudflare`, `custom`, `caddy_auto` | Certificate management method |
| `domain_name` | String | Domain name for the site |

### Certificate Managers

- **`letsencrypt`**: Uses Certbot with HTTP-01 challenge
- **`cloudflare`**: Uses DNS-01 challenge with Cloudflare API (requires API token in vault)
- **`caddy_auto`**: Caddy's automatic HTTPS (only for Caddy)
- **`custom`**: Use your own certificates (place in `/etc/ssl/`)

## Deployment Commands

### Deploy to All Servers

```bash
# Run the complete playbook
ansible-playbook playbook.yml

# Run with specific inventory
ansible-playbook -i inventory/hosts.yml playbook.yml

# Dry run (check mode)
ansible-playbook playbook.yml --check

# Run with increased verbosity
ansible-playbook playbook.yml -vv
```

### Deploy to Specific Hosts

```bash
# Deploy to specific host
ansible-playbook playbook.yml --limit web1.example.com

# Deploy to specific group
ansible-playbook playbook.yml --limit webservers

# Deploy to multiple specific hosts
ansible-playbook playbook.yml --limit "web1.example.com,web2.example.com"
```

### Target Specific Tasks

```bash
# Run only SSL certificate tasks
ansible-playbook playbook.yml --tags ssl

# Skip firewall configuration
ansible-playbook playbook.yml --skip-tags firewall

# Run only for Nginx hosts
ansible-playbook playbook.yml --extra-vars "webserver_type=nginx"
```

## SSL Certificate Management

### Let's Encrypt Setup

Certificates are automatically obtained and configured. Renewal is handled by certbot's systemd timer.

```bash
# Check certificate status on target host
certbot certificates

# Manual renewal test
certbot renew --dry-run
```

### Custom Certificates

For custom certificates, place them in:
- Certificate: `/etc/ssl/certs/{{ domain_name }}.crt`
- Private Key: `/etc/ssl/private/{{ domain_name }}.key`

### Cloudflare DNS Challenge

Add your Cloudflare API token to the vault:
```yaml
vault_cloudflare_api_token: "your_cloudflare_api_token_here"
```

## Firewall Configuration

The playbook automatically configures firewalls:

- **Ubuntu/Debian**: UFW (Uncomplicated Firewall)
- **CentOS/RHEL**: firewalld

**Allowed Ports:**
- SSH (custom port from vault)
- HTTP (80)
- HTTPS (443, if SSL enabled)

## Troubleshooting

### Connection Issues

```bash
# Test SSH connectivity
ansible webservers -m ping

# Test with specific user/port
ansible webservers -m ping -u root --ssh-extra-args="-p 2222"

# Check inventory configuration
ansible-inventory --list
```

### SSL Certificate Issues

```bash
# Check certificate on target host
ansible webservers -m shell -a "certbot certificates"

# Test SSL configuration
ansible webservers -m uri -a "url=https://{{ domain_name }} validate_certs=yes"
```

### Service Status

```bash
# Check web server status
ansible webservers -m systemd -a "name=nginx state=started" --become

# Check firewall status
ansible webservers -m shell -a "ufw status" --become
```

### Log Files

Check logs on target hosts:
- **Nginx**: `/var/log/nginx/`
- **Apache**: `/var/log/apache2/` or `/var/log/httpd/`
- **Caddy**: `/var/log/caddy/`
- **Lighttpd**: `/var/log/lighttpd/`

## Security Considerations

1. **SSH Keys**: Use key-based authentication, disable password auth
2. **Custom SSH Port**: Change default SSH port (22) to reduce automated attacks
3. **Firewall**: Only necessary ports are opened
4. **SSL/TLS**: Modern cipher suites and protocols only
5. **Security Headers**: HSTS, XSS protection, content type sniffing prevention
6. **Regular Updates**: Keep systems and certificates updated

## Customization

### Adding New Web Servers

1. Add installation tasks in the main playbook
2. Create configuration template in `templates/`
3. Add handler for service reload
4. Update inventory options documentation

### Custom SSL Providers

1. Add new certificate manager option
2. Create specific SSL acquisition tasks
3. Update templates to handle new certificate paths

### Additional Security

1. Add fail2ban installation
2. Configure log monitoring
3. Add intrusion detection systems
4. Implement automated backups

## Example Deployments

### Simple HTTP Site
```yaml
mysite.com:
  ansible_host: 10.0.0.1
  webserver_type: nginx
  use_ssl: false
  domain_name: mysite.com
```

### HTTPS with Let's Encrypt
```yaml
securesite.com:
  ansible_host: 10.0.0.2
  webserver_type: apache
  use_ssl: true
  cert_manager: letsencrypt
  domain_name: securesite.com
```

### Caddy with Auto-HTTPS
```yaml
autossl.com:
  ansible_host: 10.0.0.3
  webserver_type: caddy
  use_ssl: true
  cert_manager: caddy_auto
  domain_name: autossl.com
```

This playbook provides a robust foundation for deploying web hosting infrastructure with flexibility, security, and automation in mind.
