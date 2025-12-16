# CloudBeaver + Redshift - Complete Build Guide

## 🎯 What This Script Does

This automated script will:

1. ✅ Install all required dependencies (Java 21, Maven, Node.js 22, Yarn, Docker)
2. ✅ Clone CloudBeaver source code from GitHub
3. ✅ Add AWS Redshift driver configuration  
4. ✅ Build CloudBeaver from source with Redshift support
5. ✅ Create a Docker image: `cloudbeaver-redshift:latest`
6. ✅ Generate docker-compose.yml for easy deployment
7. ✅ Create comprehensive documentation

**Total Time:** ~15-30 minutes (depending on internet speed and system resources)

## 📋 Prerequisites

- **OS:** Debian 11/12 or Ubuntu 20.04/22.04/24.04
- **RAM:** 4GB minimum, 8GB recommended
- **Disk:** 10GB free space
- **User:** Root access (sudo)
- **Network:** Internet connection for downloading dependencies

## 🚀 Quick Start

### Step 1: Download the Script

```bash
# Save the script
chmod +x build-cloudbeaver-redshift.sh
```

### Step 2: Run the Build

```bash
# Run as root
sudo ./build-cloudbeaver-redshift.sh
```

**What happens:**
- Script runs for ~15-30 minutes
- Installs all dependencies
- Builds CloudBeaver from source
- Creates Docker image
- Outputs success message when complete

### Step 3: Start CloudBeaver

```bash
cd ~/cloudbeaver-redshift-build
docker-compose up -d
```

### Step 4: Access CloudBeaver

Open browser to: **http://localhost:8978**

Complete initial setup:
- Set admin username/password
- Configure server name
- Click "Finish"

### Step 5: Connect to Redshift

1. Click **+** button
2. Select **AWS Redshift**
3. Enter connection details:
   - Host: `your-cluster.region.redshift.amazonaws.com`
   - Port: `5439`
   - Database: `your-db`
   - Username: `your-user`
   - Password: `your-password`
4. Click **Test Connection**
5. Click **Create**

## 📦 What Gets Installed

### System Packages
- `wget`, `curl`, `git`, `build-essential`
- `ca-certificates`, `gnupg`, `lsb-release`

### Java
- **OpenJDK 21** (required for CloudBeaver)
- Location: `/usr/lib/jvm/java-21-openjdk-amd64`

### Maven
- **Apache Maven 3.9.9**
- Location: `/opt/maven`

### Node.js & Yarn
- **Node.js 22.x LTS** (with npm)
- **Yarn 4.x** (package manager)

### Docker
- **Docker Engine** (latest stable)
- **Docker Compose** (v2 plugin)

## 📁 Directory Structure

After build completes:

```
~/cloudbeaver-redshift-build/
├── cloudbeaver/                    # Source code
│   ├── server/
│   │   ├── drivers/
│   │   │   └── redshift/          # Redshift driver config
│   │   │       └── pom.xml
│   │   └── bundles/
│   │       └── io.cloudbeaver.resources.drivers.base/
│   │           └── plugin.xml     # Driver registration
│   └── deploy/
│       └── cloudbeaver/           # Built application
│           └── Dockerfile
├── docker-compose.yml             # Docker Compose config
├── README.md                      # Detailed documentation
└── test-connection.sh             # Testing helper script
```

## 🐋 Docker Commands

### Start CloudBeaver
```bash
docker-compose up -d
```

### Stop CloudBeaver
```bash
docker-compose down
```

### View Logs
```bash
docker-compose logs -f
```

### Restart CloudBeaver
```bash
docker-compose restart
```

### Remove Everything (including data)
```bash
docker-compose down -v
```

## 🔧 Customization Options

### Change Port

Edit `docker-compose.yml`:
```yaml
ports:
  - "9000:8978"  # Change 9000 to desired port
```

### Change Redshift Driver Version

Before running build script, edit the script and change:
```bash
REDSHIFT_JDBC_VERSION="2.1.0.30"  # Update version here
```

Or after build, edit `server/drivers/redshift/pom.xml` and rebuild.

### Add More Drivers

Follow the same pattern:
1. Create `server/drivers/your-driver/pom.xml`
2. Update `server/drivers/pom.xml`
3. Update `plugin.xml`
4. Rebuild

## 🧪 Testing

### Verify Installation
```bash
# Check Docker image exists
docker images | grep cloudbeaver-redshift

# Check container is running
docker ps | grep cloudbeaver

# Test web interface
curl http://localhost:8978
```

### Test Redshift Connection
```bash
cd ~/cloudbeaver-redshift-build
./test-connection.sh
```

Then follow the on-screen instructions.

## 🐛 Troubleshooting

### Build Fails

**Check Java version:**
```bash
java -version  # Should be 21
```

**Check Maven:**
```bash
mvn -version
```

**Check disk space:**
```bash
df -h
```

**View build logs:**
Build output is displayed in real-time. Look for errors.

### Docker Image Not Created

```bash
# Verify Docker is running
systemctl status docker

# Check Docker can build images
docker run hello-world
```

### Can't Connect to CloudBeaver

```bash
# Check if container is running
docker ps | grep cloudbeaver

# Check port is listening
netstat -tlnp | grep 8978

# View container logs
docker logs cloudbeaver-redshift
```

### Can't Connect to Redshift

1. **Test network connectivity:**
   ```bash
   telnet your-cluster.region.redshift.amazonaws.com 5439
   ```

2. **Check security group** - Must allow your IP on port 5439

3. **Verify cluster is available** - Check AWS Console

4. **Check credentials** - Username and password are correct

### Driver Not Found

```bash
# Enter container
docker exec -it cloudbeaver-redshift bash

# Check driver files
ls -la /opt/cloudbeaver/server/drivers/redshift/

# Check logs
cat /opt/cloudbeaver/workspace/logs/cloudbeaver.log
```

## 📊 Resource Usage

### During Build
- **CPU:** 100% (compiling code)
- **RAM:** 2-4GB
- **Disk I/O:** High (downloading + building)
- **Time:** 15-30 minutes

### During Runtime
- **CPU:** 5-10% (idle), 20-50% (active queries)
- **RAM:** 512MB-1GB
- **Disk:** ~500MB for application

## 🔐 Security Notes

### Default Credentials
- **Username:** admin
- **Password:** admin

⚠️ **Change immediately** after first login!

### Production Deployment

1. **Use HTTPS:** Configure reverse proxy (nginx/traefik)
2. **Strong passwords:** For admin and database connections
3. **Firewall:** Restrict access to CloudBeaver port
4. **IAM:** Use IAM authentication for Redshift
5. **Updates:** Rebuild periodically for security patches

## 🔄 Updating

To update CloudBeaver or drivers:

```bash
cd ~/cloudbeaver-redshift-build/cloudbeaver
git pull origin devel
cd deploy
./build.sh
cd cloudbeaver
docker build -t cloudbeaver-redshift:latest .
cd ~/cloudbeaver-redshift-build
docker-compose down
docker-compose up -d
```

## 📚 Additional Resources

- **CloudBeaver Wiki:** https://github.com/dbeaver/cloudbeaver/wiki
- **Build Guide:** https://github.com/dbeaver/cloudbeaver/wiki/Build-and-deploy
- **Adding Drivers:** https://github.com/dbeaver/cloudbeaver/wiki/Adding-new-database-drivers
- **Redshift Docs:** https://docs.aws.amazon.com/redshift/
- **JDBC Driver:** https://github.com/aws/amazon-redshift-jdbc-driver

## ❓ FAQ

**Q: Can I run this on Ubuntu?**  
A: Yes! Script works on Debian and Ubuntu (20.04, 22.04, 24.04).

**Q: Do I need to rebuild for each update?**  
A: Yes, to get latest CloudBeaver features or driver updates.

**Q: Can I add multiple drivers?**  
A: Yes! Follow the pattern for each driver you want to add.

**Q: Will this work with Redshift Serverless?**  
A: Yes! Both standard Redshift and Serverless are supported.

**Q: Can I use this in production?**  
A: Yes, but follow security best practices (HTTPS, strong passwords, etc.).

**Q: How much does this cost?**  
A: CloudBeaver CE is free. You only pay for AWS resources (Redshift).

**Q: Can I use PostgreSQL driver instead?**  
A: Redshift is PostgreSQL-compatible, but native driver is better.

## 📝 License

- **CloudBeaver:** Apache 2.0 License (open source)
- **AWS Redshift JDBC Driver:** Amazon Software License
- **This Script:** Public domain / MIT (use freely)

## 💡 Tips

1. **Save build time:** Keep `~/cloudbeaver-redshift-build` for future rebuilds
2. **Multiple versions:** Tag Docker images with versions
3. **Backup data:** Export workspace volume before major updates
4. **Monitor logs:** Check CloudBeaver logs if connections fail
5. **Use IAM:** More secure than password authentication

## 🎉 Success Indicators

After build completes, you should see:

✅ "BUILD COMPLETE!" message  
✅ Docker image: `cloudbeaver-redshift:latest`  
✅ Container running on port 8978  
✅ Can access http://localhost:8978  
✅ Redshift driver available in connection wizard  
✅ Can test connection to Redshift cluster  

---

**Ready to build?** Run: `sudo ./build-cloudbeaver-redshift.sh`

**Need help?** Check troubleshooting section or CloudBeaver GitHub issues.
