#!/bin/bash
################################################################################
# CloudBeaver Community Edition - Redshift Driver Build Script
# 
# This script automates the complete build process for CloudBeaver CE with
# AWS Redshift driver support on Debian Linux.
#
# What it does:
# 1. Installs all required dependencies (Java, Maven, Node.js, Yarn, Docker)
# 2. Clones CloudBeaver source code
# 3. Adds Redshift driver configuration
# 4. Builds CloudBeaver from source
# 5. Creates a Docker image
# 6. Provides docker-compose configuration
#
# Usage: sudo ./build-cloudbeaver-redshift.sh
################################################################################

set -e  # Exit on error (but we'll handle some errors gracefully)
set -u  # Exit on undefined variable
set -o pipefail  # Exit on pipe failures

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
WORK_DIR="${HOME}/cloudbeaver-redshift-build"
CLOUDBEAVER_REPO="https://github.com/dbeaver/cloudbeaver.git"
CLOUDBEAVER_BRANCH="devel"  # Use devel branch for latest features
REDSHIFT_JDBC_VERSION="2.1.0.30"
JAVA_VERSION="21"
NODE_VERSION="22"

################################################################################
# Helper Functions
################################################################################

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

################################################################################
# Step 1: Install System Dependencies
################################################################################

install_dependencies() {
    log_info "Installing system dependencies..."
    
    # Update package lists
    apt-get update
    
    # Install basic tools (software-properties-common only on Ubuntu)
    if grep -q "Ubuntu" /etc/os-release; then
        apt-get install -y \
            wget \
            curl \
            git \
            build-essential \
            apt-transport-https \
            ca-certificates \
            gnupg \
            lsb-release \
            software-properties-common
    else
        # Debian doesn't need software-properties-common
        apt-get install -y \
            wget \
            curl \
            git \
            build-essential \
            apt-transport-https \
            ca-certificates \
            gnupg \
            lsb-release
    fi
    
    log_success "System dependencies installed"
}

################################################################################
# Step 2: Install Java 21
################################################################################

install_java() {
    log_info "Installing Java ${JAVA_VERSION}..."
    
    if command -v java &> /dev/null; then
        CURRENT_JAVA=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}' | cut -d'.' -f1)
        if [[ "$CURRENT_JAVA" == "$JAVA_VERSION" ]]; then
            log_success "Java ${JAVA_VERSION} already installed"
            return
        fi
    fi
    
    # Install OpenJDK 21 - try different package names for different distros
    if apt-cache show openjdk-21-jdk &> /dev/null; then
        apt-get install -y openjdk-21-jdk
        JAVA_HOME_PATH="/usr/lib/jvm/java-21-openjdk-amd64"
    elif apt-cache show openjdk-21-jdk-headless &> /dev/null; then
        apt-get install -y openjdk-21-jdk-headless openjdk-21-jdk
        JAVA_HOME_PATH="/usr/lib/jvm/java-21-openjdk-amd64"
    else
        log_error "OpenJDK 21 not found in repositories"
        log_info "Trying to install default-jdk..."
        apt-get install -y default-jdk
        JAVA_HOME_PATH=$(dirname $(dirname $(readlink -f $(which java))))
    fi
    
    # Set JAVA_HOME
    export JAVA_HOME="$JAVA_HOME_PATH"
    echo "export JAVA_HOME=$JAVA_HOME_PATH" >> /etc/profile.d/java.sh
    echo "export PATH=\$PATH:\$JAVA_HOME/bin" >> /etc/profile.d/java.sh
    
    log_success "Java ${JAVA_VERSION} installed: $(java -version 2>&1 | head -n 1)"
}

################################################################################
# Step 3: Install Maven
################################################################################

install_maven() {
    log_info "Installing Apache Maven..."
    
    if command -v mvn &> /dev/null; then
        log_success "Maven already installed: $(mvn -version | head -n 1)"
        return
    fi
    
    MAVEN_VERSION="3.9.9"
    MAVEN_URL="https://archive.apache.org/dist/maven/maven-3/${MAVEN_VERSION}/binaries/apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    
    cd /opt
    wget -q "$MAVEN_URL"
    tar xzf "apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    rm "apache-maven-${MAVEN_VERSION}-bin.tar.gz"
    ln -sf "/opt/apache-maven-${MAVEN_VERSION}" /opt/maven
    
    # Add Maven to PATH
    echo "export M2_HOME=/opt/maven" >> /etc/profile.d/maven.sh
    echo "export PATH=\$PATH:\$M2_HOME/bin" >> /etc/profile.d/maven.sh
    chmod +x /etc/profile.d/maven.sh
    
    export M2_HOME=/opt/maven
    export PATH=$PATH:$M2_HOME/bin
    
    log_success "Maven installed: $(mvn -version | head -n 1)"
}

################################################################################
# Step 4: Install Node.js and Yarn
################################################################################

install_nodejs() {
    log_info "Installing Node.js ${NODE_VERSION}..."
    
    # Install Node.js from NodeSource
    curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION}.x | bash -
    apt-get install -y nodejs
    
    log_success "Node.js installed: $(node -v)"
    log_success "NPM installed: $(npm -v)"
}

install_yarn() {
    log_info "Installing Yarn..."
    
    # Check if yarn is already installed
    if command -v yarn &> /dev/null; then
        YARN_VERSION=$(yarn -v)
        log_success "Yarn already installed: v${YARN_VERSION}"
        return
    fi
    
    # Enable Corepack (comes with Node.js 16.10+)
    corepack enable 2>/dev/null || true
    
    # Try to install Yarn globally, with force if needed
    if npm install -g yarn 2>/dev/null; then
        log_success "Yarn installed: $(yarn -v)"
    else
        log_warning "Yarn installation via npm failed, trying with --force"
        npm install -g yarn --force
        log_success "Yarn installed: $(yarn -v)"
    fi
}

################################################################################
# Step 5: Install Docker
################################################################################

install_docker() {
    log_info "Installing Docker..."
    
    if command -v docker &> /dev/null; then
        log_success "Docker already installed: $(docker --version)"
        return
    fi
    
    # Detect OS
    . /etc/os-release
    
    # Add Docker's official GPG key
    install -m 0755 -d /etc/apt/keyrings
    
    if [[ "$ID" == "debian" ]]; then
        curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
        chmod a+r /etc/apt/keyrings/docker.gpg
        
        # For Debian Trixie (testing), use bookworm repo as fallback
        if [[ "$VERSION_CODENAME" == "trixie" ]] || [[ "$VERSION_CODENAME" == "sid" ]]; then
            log_warning "Debian $VERSION_CODENAME detected, using bookworm Docker repository"
            DOCKER_CODENAME="bookworm"
        else
            DOCKER_CODENAME="$VERSION_CODENAME"
        fi
        
        echo \
          "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
          $DOCKER_CODENAME stable" | \
          tee /etc/apt/sources.list.d/docker.list > /dev/null
    elif [[ "$ID" == "ubuntu" ]]; then
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
        chmod a+r /etc/apt/keyrings/docker.gpg
        
        echo \
          "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
          $VERSION_CODENAME stable" | \
          tee /etc/apt/sources.list.d/docker.list > /dev/null
    else
        log_error "Unsupported OS: $ID"
        exit 1
    fi
    
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    
    # Start Docker service
    systemctl enable docker
    systemctl start docker
    
    log_success "Docker installed: $(docker --version)"
}

################################################################################
# Step 6: Clone CloudBeaver Repository
################################################################################

clone_cloudbeaver() {
    log_info "Cloning CloudBeaver repository..."
    
    mkdir -p "$WORK_DIR"
    cd "$WORK_DIR"
    
    if [[ -d "cloudbeaver" ]]; then
        log_warning "CloudBeaver directory exists, removing..."
        rm -rf cloudbeaver
    fi
    
    git clone --branch "$CLOUDBEAVER_BRANCH" "$CLOUDBEAVER_REPO"
    cd cloudbeaver
    
    log_success "CloudBeaver repository cloned (branch: $CLOUDBEAVER_BRANCH)"
}

################################################################################
# Step 7: Add Redshift Driver Configuration
################################################################################

add_redshift_driver() {
    log_info "Adding Redshift driver configuration..."
    
    cd "$WORK_DIR/cloudbeaver"
    
    # Create Redshift driver directory
    mkdir -p server/drivers/redshift
    
    # Create pom.xml for Redshift driver
    cat > server/drivers/redshift/pom.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0" 
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" 
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd">
    <modelVersion>4.0.0</modelVersion>
    <artifactId>drivers.redshift</artifactId>
    <version>1.0.0</version>
    <parent>
        <groupId>io.cloudbeaver</groupId>
        <artifactId>drivers</artifactId>
        <version>1.0.0</version>
        <relativePath>../</relativePath>
    </parent>
    
    <properties>
        <deps.output.dir>redshift</deps.output.dir>
    </properties>
    
    <dependencies>
        <dependency>
            <groupId>com.amazon.redshift</groupId>
            <artifactId>redshift-jdbc42</artifactId>
            <version>2.1.0.30</version>
        </dependency>
    </dependencies>
</project>
EOF
    
    log_success "Created Redshift pom.xml"
    
    # Add Redshift to drivers pom.xml
    log_info "Updating drivers/pom.xml to include Redshift module..."
    
    # Backup original
    cp server/drivers/pom.xml server/drivers/pom.xml.backup
    
    # Add redshift module before </modules>
    sed -i 's|</modules>|    <module>redshift</module>\n    </modules>|' server/drivers/pom.xml
    
    log_success "Updated drivers/pom.xml"
    
    # Update plugin.xml to register Redshift driver
    log_info "Updating plugin.xml to register Redshift driver..."
    
    PLUGIN_XML="server/bundles/io.cloudbeaver.resources.drivers.base/plugin.xml"
    
    # Backup original
    cp "$PLUGIN_XML" "${PLUGIN_XML}.backup"
    
    # Create a temporary file for the updated plugin.xml
    TEMP_PLUGIN="/tmp/plugin_temp.xml"
    
    # Read the file and add Redshift entries
    awk '
    # Add resource entry before first </extension>
    /<\/extension>/ && !resource_added {
        print "        <resource name=\"drivers/redshift\"/>"
        resource_added = 1
    }
    # Add bundle entry in the bundles section
    /<extension point="org.jkiss.dbeaver.product.bundles">/ {
        in_bundles = 1
    }
    in_bundles && /<\/extension>/ && !bundle_added {
        print "        <bundle id=\"drivers.redshift\" label=\"AWS Redshift drivers\"/>"
        bundle_added = 1
        in_bundles = 0
    }
    # Add driver entries in the driver section
    /<extension point="io.cloudbeaver.driver">/ {
        in_drivers = 1
    }
    in_drivers && /<\/extension>/ && !driver_added {        
        print "        <driver id=\"postgresql:postgres-redshift-jdbc\"/>"
        driver_added = 1
        in_drivers = 0
    }
    # Print all lines
    { print }
    ' "$PLUGIN_XML" > "$TEMP_PLUGIN"
    
    # Replace original with updated version
    mv "$TEMP_PLUGIN" "$PLUGIN_XML"
    
    log_success "Updated plugin.xml"
    
    # Verify changes
    if grep -q "drivers.redshift" "$PLUGIN_XML"; then
        log_success "Redshift driver successfully registered in plugin.xml"
    else
        log_error "Failed to register Redshift driver in plugin.xml"
        log_info "You may need to manually edit: $PLUGIN_XML"
    fi
}

################################################################################
# Step 8: Build CloudBeaver
################################################################################

build_cloudbeaver() {
    log_info "Building CloudBeaver from source (this may take 10-20 minutes)..."
    
    cd "$WORK_DIR/cloudbeaver/deploy"
    
    # Run build script
    log_info "Running build.sh..."
    ./build.sh
    
    if [[ -d "cloudbeaver" ]]; then
        log_success "CloudBeaver built successfully!"
        log_info "Build output location: $WORK_DIR/cloudbeaver/deploy/cloudbeaver"
    else
        log_error "Build failed - cloudbeaver directory not found"
        exit 1
    fi
}

################################################################################
# Step 9: Create Docker Image
################################################################################

create_docker_image() {
    log_info "Creating Docker image..."
    
    cd "$WORK_DIR/cloudbeaver/deploy/cloudbeaver"
    
    # Create Dockerfile
    cat > Dockerfile << 'EOF'
FROM eclipse-temurin:21-jre-jammy

RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        libxml2 \
        && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/cloudbeaver

COPY . /opt/cloudbeaver/

RUN chmod +x /opt/cloudbeaver/*.sh

EXPOSE 8978

VOLUME ["/opt/cloudbeaver/workspace"]

ENTRYPOINT ["./run-cloudbeaver-server.sh"]
EOF
    
    log_info "Building Docker image: cloudbeaver-redshift:latest..."
    docker build -t cloudbeaver-redshift:latest .
    
    log_success "Docker image created: cloudbeaver-redshift:latest"
}

################################################################################
# Step 10: Create Docker Compose Configuration
################################################################################

create_docker_compose() {
    log_info "Creating docker-compose.yml..."
    
    cd "$WORK_DIR"
    
    cat > docker-compose.yml << 'EOF'
version: '3.8'

services:
  cloudbeaver:
    image: cloudbeaver-redshift:latest
    container_name: cloudbeaver-redshift
    ports:
      - "8978:8978"
    volumes:
      - cloudbeaver-data:/opt/cloudbeaver/workspace
    environment:
      # Server configuration
      - CLOUDBEAVER_SERVER_NAME=CloudBeaver with Redshift
      - CLOUDBEAVER_SERVER_URL=http://localhost:8978
      # Admin credentials (change these!)
      - CLOUDBEAVER_ADMIN_NAME=admin
      - CLOUDBEAVER_ADMIN_PASSWORD=admin
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8978/"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

volumes:
  cloudbeaver-data:
    driver: local
EOF
    
    log_success "docker-compose.yml created"
}

################################################################################
# Step 11: Create Usage Instructions
################################################################################

create_usage_instructions() {
    cd "$WORK_DIR"
    
    cat > README.md << 'EOF'
# CloudBeaver with Redshift Support

## What Was Built

This build includes:
- CloudBeaver Community Edition (latest from devel branch)
- AWS Redshift JDBC driver (v2.1.0.30)
- Both standard Redshift and Redshift Serverless support
- Docker image: `cloudbeaver-redshift:latest`

## Quick Start

### Option 1: Docker Compose (Recommended)

```bash
cd ~/cloudbeaver-redshift-build
docker-compose up -d
```

Access CloudBeaver at: http://localhost:8978

### Option 2: Docker Run

```bash
docker run -d \
  --name cloudbeaver-redshift \
  -p 8978:8978 \
  -v cloudbeaver-data:/opt/cloudbeaver/workspace \
  --restart unless-stopped \
  cloudbeaver-redshift:latest
```

### Option 3: Run Without Docker

```bash
cd ~/cloudbeaver-redshift-build/cloudbeaver/deploy/cloudbeaver
./run-server.sh
```

## Initial Configuration

1. Open http://localhost:8978 in your browser
2. Complete the initial setup wizard:
   - Set administrator username and password
   - Configure server name and session timeout
   - Click "Finish"

## Connecting to Redshift

1. Click the **+** button to add a new connection
2. Select **AWS Redshift** or **AWS Redshift Serverless**
3. Fill in connection details:
   - **Host**: your-cluster.region.redshift.amazonaws.com
   - **Port**: 5439
   - **Database**: your-database-name
   - **Username**: your-username
   - **Password**: your-password
4. Click **Test Connection**
5. Click **Create**

### Connection String Examples

**Standard Redshift:**
```
jdbc:redshift://my-cluster.abc123.us-east-1.redshift.amazonaws.com:5439/mydb
```

**Redshift Serverless:**
```
jdbc:redshift://my-workgroup.123456.us-west-2.redshift-serverless.amazonaws.com:5439/dev
```

**With IAM Authentication:**
```
jdbc:redshift:iam://my-cluster:us-east-1/mydb?Profile=default
```

## Configuration Files

- **docker-compose.yml**: Docker Compose configuration
- **Dockerfile**: Docker image definition (in deploy/cloudbeaver/)
- **server/drivers/redshift/pom.xml**: Redshift driver Maven config
- **server/bundles/io.cloudbeaver.resources.drivers.base/plugin.xml**: Driver registration

## Troubleshooting

### Check if Container is Running

```bash
docker ps | grep cloudbeaver
```

### View Logs

```bash
docker logs cloudbeaver-redshift
```

### Access Container Shell

```bash
docker exec -it cloudbeaver-redshift bash
```

### Verify Redshift Driver

Inside container:
```bash
ls -la /opt/cloudbeaver/server/drivers/redshift/
```

### Check CloudBeaver Logs

```bash
docker exec cloudbeaver-redshift cat workspace/logs/cloudbeaver.log
```

### Connection Issues

1. Verify Redshift cluster is accessible:
   ```bash
   telnet your-cluster.region.redshift.amazonaws.com 5439
   ```

2. Check security group allows your IP on port 5439

3. Ensure Redshift cluster is in "Available" state

4. For IAM auth, verify AWS credentials are configured

## Rebuilding

To rebuild with changes:

```bash
cd ~/cloudbeaver-redshift-build/cloudbeaver
# Make your changes
cd deploy
./build.sh
cd cloudbeaver
docker build -t cloudbeaver-redshift:latest .
docker-compose down
docker-compose up -d
```

## Updating Redshift Driver Version

Edit `server/drivers/redshift/pom.xml` and change version:

```xml
<dependency>
    <groupId>com.amazon.redshift</groupId>
    <artifactId>redshift-jdbc42</artifactId>
    <version>2.1.0.30</version>  <!-- Change this -->
</dependency>
```

Then rebuild.

## Data Persistence

All data is stored in the Docker volume `cloudbeaver-data`. To back up:

```bash
docker run --rm \
  -v cloudbeaver-data:/data \
  -v $(pwd):/backup \
  busybox tar czf /backup/cloudbeaver-backup.tar.gz /data
```

To restore:

```bash
docker run --rm \
  -v cloudbeaver-data:/data \
  -v $(pwd):/backup \
  busybox tar xzf /backup/cloudbeaver-backup.tar.gz -C /
```

## Port Configuration

To change the port, edit docker-compose.yml:

```yaml
ports:
  - "9000:8978"  # Change 9000 to desired port
```

## Security Recommendations

1. **Change default admin password** immediately after first login
2. **Use strong passwords** for database connections
3. **Enable HTTPS** for production deployments
4. **Restrict network access** using firewall rules
5. **Use IAM authentication** for AWS Redshift when possible
6. **Keep CloudBeaver updated** by rebuilding periodically

## Additional Drivers

To add more drivers, follow the same pattern:

1. Create `server/drivers/your-driver/pom.xml`
2. Add module to `server/drivers/pom.xml`
3. Update `server/bundles/io.cloudbeaver.resources.drivers.base/plugin.xml`
4. Rebuild

See: https://github.com/dbeaver/cloudbeaver/wiki/Adding-new-database-drivers

## Support

- CloudBeaver Wiki: https://github.com/dbeaver/cloudbeaver/wiki
- CloudBeaver Issues: https://github.com/dbeaver/cloudbeaver/issues
- AWS Redshift Docs: https://docs.aws.amazon.com/redshift/
- Redshift JDBC Driver: https://github.com/aws/amazon-redshift-jdbc-driver

## License

- CloudBeaver: Apache 2.0 License
- AWS Redshift JDBC Driver: Amazon Software License

---

**Build Date**: $(date)
**CloudBeaver Branch**: devel
**Redshift JDBC Version**: 2.1.0.30
EOF
    
    log_success "README.md created"
}

################################################################################
# Step 12: Create Test Script
################################################################################

create_test_script() {
    cd "$WORK_DIR"
    
    cat > test-connection.sh << 'EOF'
#!/bin/bash
# Test Redshift connection

echo "Testing CloudBeaver Redshift Connection"
echo "========================================"
echo ""
echo "Prerequisites:"
echo "1. CloudBeaver is running (docker-compose up -d)"
echo "2. You have Redshift cluster credentials"
echo ""
echo "Manual Test Steps:"
echo "1. Open http://localhost:8978"
echo "2. Login with admin credentials"
echo "3. Click '+' to add new connection"
echo "4. Select 'AWS Redshift' driver"
echo "5. Fill in your Redshift connection details"
echo "6. Click 'Test Connection'"
echo ""
echo "Expected Result: 'Connected' message"
echo ""
echo "If connection fails, check:"
echo "- Security group allows your IP on port 5439"
echo "- Cluster is in 'Available' state"
echo "- Credentials are correct"
echo "- Network connectivity: telnet <host> 5439"
EOF
    
    chmod +x test-connection.sh
    
    log_success "test-connection.sh created"
}

################################################################################
# Main Execution
################################################################################

main() {
    echo "================================================================================"
    echo "CloudBeaver Community Edition with Redshift Driver - Build Script"
    echo "================================================================================"
    echo ""
    
    check_root
    
    log_info "Starting automated build process..."
    log_info "Work directory: $WORK_DIR"
    echo ""
    
    # Execute build steps
    install_dependencies
    install_java
    install_maven
    install_nodejs
    
    # Yarn installation might fail if already exists, but that's OK
    install_yarn || log_warning "Yarn installation had issues but may already be installed"
    
    install_docker
    clone_cloudbeaver
    add_redshift_driver
    build_cloudbeaver
    create_docker_image
    create_docker_compose
    create_usage_instructions
    create_test_script
    
    echo ""
    echo "================================================================================"
    log_success "BUILD COMPLETE!"
    echo "================================================================================"
    echo ""
    echo "📦 Docker Image: cloudbeaver-redshift:latest"
    echo "📁 Build Directory: $WORK_DIR"
    echo "📄 Documentation: $WORK_DIR/README.md"
    echo ""
    echo "🚀 Quick Start:"
    echo "   cd $WORK_DIR"
    echo "   docker-compose up -d"
    echo "   "
    echo "   Open: http://localhost:8978"
    echo ""
    echo "📖 For detailed instructions, see: $WORK_DIR/README.md"
    echo ""
    echo "================================================================================"
}

# Run main function
main "$@"
