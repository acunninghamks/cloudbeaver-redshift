# 🚀 CloudBeaver + Redshift - Automated Build Solution

## ✨ What This Is

A **complete, automated, single-script solution** to build CloudBeaver Community Edition from source with AWS Redshift driver support on Debian Linux, packaged as a Docker container.

## 📦 Files Included

### 1. **build-cloudbeaver-redshift.sh** (⭐ Main Script)
**This is what you run.** Complete automated build that:
- Installs all dependencies (Java, Maven, Node.js, Yarn, Docker)
- Clones and configures CloudBeaver source
- Adds Redshift driver
- Builds from source
- Creates Docker image
- Generates docker-compose.yml

**Runtime:** 15-30 minutes  
**Result:** Running CloudBeaver with Redshift support in Docker

### 2. **COMPLETE-SOLUTION-OVERVIEW.md**
High-level overview of what the solution does and why it's special.

### 3. **INSTALLATION-GUIDE.md**
Step-by-step walkthrough with:
- Prerequisites
- Installation steps
- Troubleshooting
- FAQ
- Security tips

## ⚡ Quick Start (3 Steps)

### Step 1: Prepare
```bash
# On a fresh Debian 11/12 or Ubuntu 20.04/22.04/24.04 server
chmod +x build-cloudbeaver-redshift.sh
```

### Step 2: Build
```bash
# Run the automated build (takes 15-30 minutes)
sudo ./build-cloudbeaver-redshift.sh
```

The script will:
- ✅ Install Java 21, Maven, Node.js, Yarn, Docker
- ✅ Clone CloudBeaver source
- ✅ Configure Redshift driver
- ✅ Build everything from source
- ✅ Create Docker image: `cloudbeaver-redshift:latest`
- ✅ Generate docker-compose.yml

### Step 3: Run
```bash
# Start CloudBeaver
cd ~/cloudbeaver-redshift-build
docker-compose up -d

# Access at: http://localhost:8978
```

## 🎯 What You Get

After the build completes:

1. **Docker Image:** `cloudbeaver-redshift:latest`
2. **Running Container:** CloudBeaver on port 8978
3. **Redshift Support:** Native AWS Redshift driver included
4. **Documentation:** Complete guides and examples
5. **Production Ready:** Health checks, persistence, auto-restart

## 📋 Requirements

- **OS:** Debian 11+ or Ubuntu 20.04+
- **CPU:** 2+ cores (4+ recommended)
- **RAM:** 4GB minimum (8GB recommended)
- **Disk:** 10GB free space
- **User:** Root/sudo access
- **Network:** Internet connection

## 🔍 How It Works

### The Magic Behind the Script

1. **Dependency Installation** - Installs all build tools
2. **Source Download** - Clones CloudBeaver from GitHub
3. **Driver Configuration** - Creates these files:
   - `server/drivers/redshift/pom.xml` (Maven config)
   - Updates `server/drivers/pom.xml` (adds redshift module)
   - Updates `plugin.xml` (registers driver)
4. **Build Process** - Compiles backend (Java) + frontend (React)
5. **Docker Packaging** - Creates optimized container image
6. **Documentation** - Generates usage docs

### Why This Approach Works

Unlike the pre-built CloudBeaver images (which only support Redshift in paid editions), this:
- ✅ Builds from **official source code**
- ✅ Adds Redshift driver **during build**
- ✅ Works with **Community Edition**
- ✅ Is completely **free and open source**

## 🎓 Read This First

**New to CloudBeaver?** → Read **COMPLETE-SOLUTION-OVERVIEW.md**  
**Ready to install?** → Read **INSTALLATION-GUIDE.md**  
**Just want to build?** → Run **build-cloudbeaver-redshift.sh**

## ⚠️ Important Notes

### About Community Edition vs Paid Editions

**This solution adds Redshift to Community Edition by building from source.**

The pre-built Docker images from DBeaver only include Redshift in paid editions. By building from source, we can add any driver we want to Community Edition.

### First-Time Users

1. **Read INSTALLATION-GUIDE.md** - Has all the details
2. **Run on a test server first** - Verify everything works
3. **Change default passwords** - Security first!

### Production Deployments

For production use:
- ✅ Enable HTTPS (use reverse proxy)
- ✅ Use strong passwords
- ✅ Configure firewall rules
- ✅ Enable IAM auth for Redshift
- ✅ Set up monitoring
- ✅ Regular backups

## 🧪 Testing

After build completes:

```bash
# Check Docker image exists
docker images | grep cloudbeaver-redshift

# Start container
cd ~/cloudbeaver-redshift-build
docker-compose up -d

# Check it's running
docker ps | grep cloudbeaver

# Access web UI
curl http://localhost:8978

# Open browser to http://localhost:8978
# Complete setup wizard
# Add Redshift connection
```

## 🐛 Troubleshooting

### Build Fails
- Check internet connection
- Verify you have sudo/root access
- Ensure 10GB free disk space
- Check INSTALLATION-GUIDE.md troubleshooting section

### Can't Access CloudBeaver
- Check Docker container is running: `docker ps`
- Check port 8978 is open: `netstat -tlnp | grep 8978`
- Check firewall allows connections

### Redshift Connection Fails
- Verify security group allows your IP on port 5439
- Check cluster is in "Available" state
- Test connectivity: `telnet cluster-host 5439`
- Verify credentials are correct

## 📚 Next Steps

After successful build:

1. **Open CloudBeaver:** http://localhost:8978
2. **Complete setup wizard**
3. **Add Redshift connection**
4. **Start querying!**

For detailed instructions, see **INSTALLATION-GUIDE.md**.

## 🆘 Need Help?

1. Check **INSTALLATION-GUIDE.md** - Comprehensive troubleshooting
2. Check **COMPLETE-SOLUTION-OVERVIEW.md** - Technical details
3. CloudBeaver Issues: https://github.com/dbeaver/cloudbeaver/issues
4. AWS Redshift Docs: https://docs.aws.amazon.com/redshift/

## 📝 License

- **This script:** MIT / Public Domain (use freely)
- **CloudBeaver:** Apache 2.0 License
- **Redshift JDBC Driver:** Amazon Software License

---

## 🎉 Ready to Build?

```bash
sudo ./build-cloudbeaver-redshift.sh
```

**That's it!** Everything else is automated. Grab some coffee ☕ and wait 15-30 minutes.

**Questions?** Read the INSTALLATION-GUIDE.md first!

**Enjoy your CloudBeaver + Redshift setup! 🚀**
