# ⭐ StarDock - Stellar PBX Management

**Complete Asterisk Docker Management System with Auto-Backup & Restore**

> 🚀 "Seamless Asterisk Deployment & Management"

## 📞 Overview

StarDock is a comprehensive Ruby-based management system for Asterisk PBX deployed in Docker containers. It provides automated installation, configuration, backup, and restore capabilities with a user-friendly shell interface.

## ✨ Key Features

### 🔧 **Complete Automation**
- **One-Click Installation**: Deploy latest Asterisk Docker with pre-configured settings
- **Auto-Configuration**: Generates all necessary config files (pjsip.conf, extensions.conf, etc.)
- **Backup & Restore**: Timestamp-based backup system with full environment restore

### 📞 **PBX Capabilities**
- **7 Extension Support**: Pre-configured extensions (100, 101, 102, 6, 900, 901, fxo1)
- **PSTN Integration**: HT813 FXO gateway support with IVR system
- **Voice Menu**: "팀마일스톤입니다" greeting with DTMF routing
- **Analog Support**: HT810 FXS gateway for analog phones

### 🐳 **Docker-Based**
- **Latest Asterisk**: Version 20.11.1 in optimized container
- **Health Monitoring**: Built-in health checks and status monitoring  
- **Easy Management**: Docker Compose based deployment

## 🚀 Quick Start

### Prerequisites
- Docker & Docker Compose
- Ruby 3.0+
- Ubuntu/Debian Linux

### Installation
```bash
# Clone and setup
git clone https://github.com/teammilestone/star_dock.git
cd star_dock
chmod +x *.sh *.rb

# Quick install
./quick_install.sh
```

## 📁 Project Structure

```
star_dock/
├── 📄 README.md                    # This file
├── 💎 asterisk_manager.rb          # Main Ruby management class
├── ⚙️ asterisk_config.yml          # Configuration file
├── 🖥️ manage_asterisk.sh           # Interactive shell menu
├── ⚡ quick_install.sh             # One-click installer
└── 📋 작업일지2025-08-06-*.md      # Development log (Korean)
```

## 💎 Ruby Class Usage

```ruby
# Initialize manager
manager = AsteriskDockerManager.new

# Full installation
manager.full_installation

# Backup current config
backup_path = manager.backup_current_config

# Restore from backup
manager.restore_from_backup(backup_path)

# Test configuration
manager.test_configuration
```

## 🖥️ Shell Commands

```bash
# Interactive management menu
./manage_asterisk.sh

# Ruby script direct usage
ruby asterisk_manager.rb install           # Full installation
ruby asterisk_manager.rb backup            # Backup current config
ruby asterisk_manager.rb restore <path>    # Restore from backup
ruby asterisk_manager.rb list              # List backups
ruby asterisk_manager.rb test              # Test configuration
ruby asterisk_manager.rb cleanup           # Clean old backups
```

## 📞 Extension Configuration

| Extension | Password | Purpose |
|-----------|----------|---------|
| 100 | pass100! | SIP Softphone |
| 101 | pass101! | SIP Softphone |
| 102 | test102 | Test Account |
| 6 | password6 | Special Extension |
| 900 | ht810fxs900 | HT810 FXS (Analog) |
| 901 | ht810fxs901 | HT810 FXS (Analog) |
| fxo1 | aaabbb111 | HT813 FXO (PSTN) |

## 📋 PSTN IVR System

**DID**: 024573634

**Call Flow**:
1. Incoming call → **"팀마일스톤입니다"** greeting
2. DTMF routing:
   - **1** → Extension 100
   - **2** → Extension 101  
   - **6** → Extension 6
   - **9** → Extension 901
   - **No input** → Default to Extension 100

## 🔧 Configuration Files

### Docker Configuration
- **Base Image**: `mlan/asterisk:latest` (Asterisk 20.11.1)
- **Network Mode**: Host (for NAT traversal)
- **Health Checks**: Enabled
- **Auto-restart**: Always

### Asterisk Configuration
- **PJSIP**: Modern SIP stack with NAT optimization
- **Extensions**: Complete dial plan with internal/PSTN routing
- **Modules**: Optimized module loading
- **RTP**: Port range 10000-20000

## 🔄 Backup System

### Features
- **Automatic timestamping**: `backup-YYYYMMDD-HHMMSS`
- **Complete environment**: Docker configs, Asterisk settings, container info
- **Retention policy**: Configurable cleanup (default 30 days)
- **Restore verification**: Post-restore testing

### Backup Locations
```
~/asterisk-backups/
├── backup-20250806-203948/
│   ├── asterisk-docker/          # Docker environment
│   ├── container_info.json       # Container state
│   └── backup_info.yml           # Backup metadata
└── backup-20250807-003237/
    └── ...
```

## 🧪 Testing

### Automated Tests
- **Extension Registration**: All 7 extensions
- **SIP Authentication**: Digest authentication with QOP
- **Container Health**: Docker health checks
- **Configuration Validation**: Syntax and connectivity

### Manual Testing
```bash
# Test all extensions
ruby asterisk_manager.rb test

# Check specific extension (Python script included)
python3 test_extension.py 101 pass101!
```

## 🔍 Troubleshooting

### Common Issues

**Docker Permission Issues**:
```bash
# Add user to docker group
sudo usermod -aG docker $USER
# Logout and login again
```

**Ruby Dependencies**:
```bash
# Install Ruby
sudo apt-get install ruby
# Install required gems (if needed)
gem install yaml json
```

**Port Conflicts**:
- Check if ports 5060, 5062 are available
- Modify `asterisk_config.yml` if needed

### Container Management
```bash
# Check container status  
docker ps | grep asterisk

# View container logs
docker logs asterisk-pbx -f

# Access Asterisk console
docker exec -it asterisk-pbx asterisk -r

# Restart container
cd asterisk-docker && docker compose restart
```

## 📈 System Requirements

### Minimum Requirements
- **OS**: Ubuntu 20.04+ / Debian 11+
- **Memory**: 2GB RAM
- **Storage**: 10GB available space
- **Network**: Internet access for Docker images

### Recommended
- **Memory**: 4GB+ RAM  
- **CPU**: 2+ cores
- **Storage**: 20GB+ for logs and backups

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📋 Development Log

See [작업일지2025-08-06-asterisk-restoration.md](./작업일지2025-08-06-asterisk-restoration.md) for detailed development history and technical decisions (in Korean).

## 📄 License

MIT License - see LICENSE file for details.

## 🏢 Organization

Developed by **Team Milestone** organization.

---

**⭐ StarDock** - Making Asterisk deployment as smooth as starlight! ✨