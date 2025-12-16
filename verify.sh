#!/bin/bash
################################################################################
# CloudBeaver Redshift Driver Verification Script
#
# This script checks if the Redshift driver was properly included in the
# CloudBeaver build by examining:
# 1. Source files (pom.xml, plugin.xml)
# 2. Built artifacts (JAR files)
# 3. Docker image contents
# 4. Running container configuration
################################################################################

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0
WARNINGS=0

print_header() {
    echo ""
    echo "================================================================================"
    echo "$1"
    echo "================================================================================"
    echo ""
}

check_pass() {
    echo -e "${GREEN}✓ PASS${NC} - $1"
    ((PASSED++))
}

check_fail() {
    echo -e "${RED}✗ FAIL${NC} - $1"
    ((FAILED++))
}

check_warn() {
    echo -e "${YELLOW}⚠ WARN${NC} - $1"
    ((WARNINGS++))
}

check_info() {
    echo -e "${BLUE}ℹ INFO${NC} - $1"
}

print_header "CloudBeaver Redshift Driver Verification"

################################################################################
# Check 1: Source Code Configuration
################################################################################

print_header "Check 1: Source Code Configuration"

BUILD_DIR="/root/cloudbeaver-redshift-build/cloudbeaver"

if [[ ! -d "$BUILD_DIR" ]]; then
    check_fail "Build directory not found: $BUILD_DIR"
else
    check_pass "Build directory exists: $BUILD_DIR"
    
    # Check 1.1: Redshift driver pom.xml
    if [[ -f "$BUILD_DIR/server/drivers/redshift/pom.xml" ]]; then
        check_pass "Redshift driver pom.xml exists"
        
        # Verify it contains the correct artifact
        if grep -q "redshift-jdbc42" "$BUILD_DIR/server/drivers/redshift/pom.xml"; then
            check_pass "pom.xml contains redshift-jdbc42 dependency"
        else
            check_fail "pom.xml missing redshift-jdbc42 dependency"
        fi
    else
        check_fail "Redshift driver pom.xml not found"
    fi
    
    # Check 1.2: Drivers pom.xml includes redshift module
    if [[ -f "$BUILD_DIR/server/drivers/pom.xml" ]]; then
        if grep -q "<module>redshift</module>" "$BUILD_DIR/server/drivers/pom.xml"; then
            check_pass "drivers/pom.xml includes redshift module"
        else
            check_fail "drivers/pom.xml missing redshift module"
        fi
    else
        check_fail "drivers/pom.xml not found"
    fi
    
    # Check 1.3: plugin.xml registration
    PLUGIN_XML="$BUILD_DIR/server/bundles/io.cloudbeaver.resources.drivers.base/plugin.xml"
    if [[ -f "$PLUGIN_XML" ]]; then
        check_pass "plugin.xml exists"
        
        # Check for resource
        if grep -q 'name="drivers/redshift"' "$PLUGIN_XML"; then
            check_pass "plugin.xml contains drivers/redshift resource"
        else
            check_fail "plugin.xml missing drivers/redshift resource"
        fi
        
        # Check for bundle
        if grep -q 'id="drivers.redshift"' "$PLUGIN_XML"; then
            check_pass "plugin.xml contains drivers.redshift bundle"
        else
            check_fail "plugin.xml missing drivers.redshift bundle"
        fi
        
        # Check for driver IDs
        if grep -q 'id="redshift:redshift"' "$PLUGIN_XML"; then
            check_pass "plugin.xml contains redshift:redshift driver"
        else
            check_fail "plugin.xml missing redshift:redshift driver"
        fi
        
        if grep -q 'id="redshift:redshift_serverless"' "$PLUGIN_XML"; then
            check_pass "plugin.xml contains redshift:redshift_serverless driver"
        else
            check_warn "plugin.xml missing redshift:redshift_serverless driver"
        fi
    else
        check_fail "plugin.xml not found"
    fi
fi

################################################################################
# Check 2: Built Artifacts
################################################################################

print_header "Check 2: Built Artifacts (JAR Files)"

DEPLOY_DIR="$BUILD_DIR/deploy/cloudbeaver"

if [[ ! -d "$DEPLOY_DIR" ]]; then
    check_fail "Deploy directory not found: $DEPLOY_DIR"
else
    check_pass "Deploy directory exists: $DEPLOY_DIR"
    
    # Check 2.1: Redshift driver directory in deployed build
    if [[ -d "$DEPLOY_DIR/server/drivers/redshift" ]]; then
        check_pass "Redshift driver directory exists in deployment"
        
        # List JAR files
        JAR_COUNT=$(find "$DEPLOY_DIR/server/drivers/redshift" -name "*.jar" 2>/dev/null | wc -l)
        if [[ $JAR_COUNT -gt 0 ]]; then
            check_pass "Found $JAR_COUNT JAR file(s) in redshift driver directory"
            echo ""
            check_info "JAR files found:"
            find "$DEPLOY_DIR/server/drivers/redshift" -name "*.jar" -exec basename {} \;
            echo ""
        else
            check_fail "No JAR files found in redshift driver directory"
        fi
    else
        check_fail "Redshift driver directory not found in deployment"
    fi
    
    # Check 2.2: Check if Maven dependencies were downloaded
    MAVEN_TARGET="$BUILD_DIR/server/drivers/redshift/target"
    if [[ -d "$MAVEN_TARGET" ]]; then
        check_pass "Maven target directory exists for redshift driver"
        
        MAVEN_JAR_COUNT=$(find "$MAVEN_TARGET" -name "*.jar" 2>/dev/null | wc -l)
        if [[ $MAVEN_JAR_COUNT -gt 0 ]]; then
            check_pass "Found $MAVEN_JAR_COUNT JAR file(s) in Maven target directory"
        else
            check_warn "No JAR files in Maven target directory (may not have been built yet)"
        fi
    else
        check_warn "Maven target directory not found (driver may not have been built)"
    fi
fi

################################################################################
# Check 3: Docker Image
################################################################################

print_header "Check 3: Docker Image Contents"

# Check if Docker is available
if ! command -v docker &> /dev/null; then
    check_warn "Docker command not available, skipping Docker checks"
else
    # Check if image exists
    if docker images cloudbeaver-redshift:latest --format "{{.Repository}}" 2>/dev/null | grep -q cloudbeaver-redshift; then
        check_pass "Docker image 'cloudbeaver-redshift:latest' exists"
        
        # Show image size
        IMAGE_SIZE=$(docker images cloudbeaver-redshift:latest --format "{{.Size}}")
        check_info "Image size: $IMAGE_SIZE"
        
        # Check image contents
        echo ""
        check_info "Inspecting image contents for Redshift driver..."
        
        if docker run --rm --entrypoint /bin/sh cloudbeaver-redshift:latest -c "ls -la /opt/cloudbeaver/server/drivers/redshift 2>/dev/null" | grep -q jar; then
            check_pass "Redshift driver JAR files found in Docker image"
            echo ""
            docker run --rm --entrypoint /bin/sh cloudbeaver-redshift:latest -c "ls -lh /opt/cloudbeaver/server/drivers/redshift/*.jar 2>/dev/null"
            echo ""
        else
            check_fail "Redshift driver JAR files NOT found in Docker image"
        fi
        
    else
        check_fail "Docker image 'cloudbeaver-redshift:latest' not found"
        check_info "Available images:"
        docker images | grep -E "(REPOSITORY|cloudbeaver)" || echo "No cloudbeaver images found"
    fi
fi

################################################################################
# Check 4: Running Container
################################################################################

print_header "Check 4: Running Container"

if ! command -v docker &> /dev/null; then
    check_warn "Docker command not available, skipping container checks"
else
    CONTAINER_NAME="cloudbeaver-redshift"
    
    if docker ps --format "{{.Names}}" | grep -q "^${CONTAINER_NAME}$"; then
        check_pass "Container '$CONTAINER_NAME' is running"
        
        # Check driver files in running container
        echo ""
        check_info "Checking driver files in running container..."
        
        if docker exec "$CONTAINER_NAME" ls -la /opt/cloudbeaver/server/drivers/redshift 2>/dev/null | grep -q jar; then
            check_pass "Redshift driver files accessible in running container"
            echo ""
            docker exec "$CONTAINER_NAME" ls -lh /opt/cloudbeaver/server/drivers/redshift/*.jar 2>/dev/null
            echo ""
        else
            check_fail "Redshift driver files NOT accessible in running container"
        fi
        
        # Check CloudBeaver logs for driver loading
        echo ""
        check_info "Checking CloudBeaver logs for Redshift driver mentions..."
        
        if docker logs "$CONTAINER_NAME" 2>&1 | grep -i redshift | head -5; then
            check_info "Found Redshift mentions in logs (see above)"
        else
            check_warn "No Redshift mentions found in container logs"
        fi
        
    else
        check_warn "Container '$CONTAINER_NAME' is not running"
        check_info "Start it with: docker compose up -d"
    fi
fi

################################################################################
# Check 5: DBeaver Platform Configuration
################################################################################

print_header "Check 5: DBeaver Platform Driver Configuration"

# Check if DBeaver source has Redshift driver configuration
DBEAVER_DIR="/root/cloudbeaver-redshift-build/dbeaver"

if [[ -d "$DBEAVER_DIR" ]]; then
    check_pass "DBeaver platform directory exists"
    
    # Search for Redshift driver definitions in DBeaver plugins
    REDSHIFT_PLUGINS=$(find "$DBEAVER_DIR" -name "plugin.xml" -exec grep -l "redshift" {} \; 2>/dev/null)
    
    if [[ -n "$REDSHIFT_PLUGINS" ]]; then
        check_pass "Found Redshift driver definitions in DBeaver platform"
        echo ""
        check_info "Plugin files with Redshift configuration:"
        echo "$REDSHIFT_PLUGINS" | while read file; do
            echo "  - $file"
        done
        echo ""
    else
        check_warn "No Redshift driver definitions found in DBeaver platform"
        check_info "Redshift may be in a separate plugin not yet integrated"
    fi
else
    check_warn "DBeaver platform directory not found (optional for build)"
fi

################################################################################
# Check 6: Web UI Accessibility
################################################################################

print_header "Check 6: Web UI Accessibility"

if command -v curl &> /dev/null; then
    if curl -f -s -o /dev/null http://localhost:8978; then
        check_pass "CloudBeaver web UI is accessible at http://localhost:8978"
        
        # Try to fetch the driver list from the UI (this may not work without authentication)
        check_info "Manual check needed: Open http://localhost:8978 and look for Redshift in driver list"
    else
        check_warn "CloudBeaver web UI not accessible at http://localhost:8978"
        check_info "Container may still be starting, or not running"
    fi
else
    check_warn "curl not available, skipping web UI check"
fi

################################################################################
# Summary
################################################################################

print_header "Verification Summary"

echo "Checks Passed:   ${GREEN}${PASSED}${NC}"
echo "Checks Failed:   ${RED}${FAILED}${NC}"
echo "Warnings:        ${YELLOW}${WARNINGS}${NC}"
echo ""

if [[ $FAILED -eq 0 ]]; then
    echo -e "${GREEN}════════════════════════════════════════════════════════════════════════════════"
    echo -e "✓ All critical checks passed!"
    echo -e "════════════════════════════════════════════════════════════════════════════════${NC}"
    echo ""
    echo "Next Steps:"
    echo "1. Open http://localhost:8978 in your browser"
    echo "2. Complete initial setup if needed"
    echo "3. Click '+' to add new connection"
    echo "4. Look for 'AWS Redshift' or 'Redshift' in the driver list"
    echo ""
    echo "If you don't see Redshift in the UI driver list, check:"
    echo "  - CloudBeaver logs: docker logs cloudbeaver-redshift"
    echo "  - Driver configuration in CloudBeaver admin panel"
    echo ""
else
    echo -e "${RED}════════════════════════════════════════════════════════════════════════════════"
    echo -e "✗ Some checks failed - Redshift driver may not be properly configured"
    echo -e "════════════════════════════════════════════════════════════════════════════════${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "1. Review the failed checks above"
    echo "2. Check build logs for errors"
    echo "3. Ensure Maven build completed successfully"
    echo "4. Rebuild if necessary: cd $BUILD_DIR/deploy && ./build.sh"
    echo ""
fi

if [[ $WARNINGS -gt 0 ]]; then
    echo "Note: Warnings indicate potential issues but may not prevent functionality"
    echo ""
fi

################################################################################
# Additional Diagnostic Information
################################################################################

print_header "Additional Diagnostic Information"

echo "Build Directory Structure:"
if [[ -d "$BUILD_DIR" ]]; then
    echo ""
    echo "Server drivers directory:"
    ls -la "$BUILD_DIR/server/drivers/" 2>/dev/null | grep -E "^d.*redshift|^total" || echo "  (unable to list)"
    echo ""
    
    if [[ -d "$DEPLOY_DIR" ]]; then
        echo "Deployed drivers directory:"
        ls -la "$DEPLOY_DIR/server/drivers/" 2>/dev/null | grep -E "^d.*redshift|^total" || echo "  (unable to list)"
        echo ""
    fi
fi

echo "Docker Information:"
if command -v docker &> /dev/null; then
    echo "  Images:"
    docker images | grep -E "REPOSITORY|cloudbeaver" || echo "    (none found)"
    echo ""
    echo "  Containers:"
    docker ps -a | grep -E "CONTAINER|cloudbeaver" || echo "    (none found)"
else
    echo "  Docker not available"
fi

echo ""
echo "═══════════════════════════════════════════════════════════════════════════════"
echo "Verification Complete"
echo "═══════════════════════════════════════════════════════════════════════════════"