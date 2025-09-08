#!/bin/bash
# deploy.sh - Web hosting deployment script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Default values
INVENTORY="inventory/hosts.yml"
PLAYBOOK="playbook.yml"
LIMIT=""
TAGS=""
SKIP_TAGS=""
CHECK_MODE=false
VERBOSE=""

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -i, --inventory FILE    Inventory file (default: inventory/hosts.yml)"
    echo "  -l, --limit HOST        Limit execution to specific hosts"
    echo "  -t, --tags TAGS         Run only tasks with specific tags"
    echo "  -s, --skip-tags TAGS    Skip tasks with specific tags"
    echo "  -c, --check             Run in check mode (dry run)"
    echo "  -v, --verbose           Verbose output (-v, -vv, -vvv)"
    echo "  -h, --help              Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0                                    # Deploy to all hosts"
    echo "  $0 -l web1.example.com               # Deploy to specific host"
    echo "  $0 -c                                # Dry run"
    echo "  $0 -t ssl                            # Run only SSL tasks"
    echo "  $0 -s firewall                       # Skip firewall tasks"
    echo "  $0 -l webservers -v                  # Deploy to webservers with verbose output"
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if ansible is installed
    if ! command -v ansible-playbook &> /dev/null; then
        print_error "Ansible is not installed. Please install ansible first."
        exit 1
    fi
    
    # Check if playbook exists
    if [[ ! -f "$PLAYBOOK" ]]; then
        print_error "Playbook file '$PLAYBOOK' not found."
        exit 1
    fi
    
    # Check if inventory exists
    if [[ ! -f "$INVENTORY" ]]; then
        print_error "Inventory file '$INVENTORY' not found."
        exit 1
    fi
    
    # Check if vault password file exists
    if [[ ! -f ".vault_pass" ]]; then
        print_warning "Vault password file '.vault_pass' not found."
        print_warning "You may be prompted for vault password during execution."
    fi
    
    print_success "Prerequisites check completed."
}

# Function to validate inventory
validate_inventory() {
    print_status "Validating inventory..."
    
    if ansible-inventory -i "$INVENTORY" --list &> /dev/null; then
        print_success "Inventory validation passed."
    else
        print_error "Inventory validation failed. Please check your inventory file."
        exit 1
    fi
}

# Function to test connectivity
test_connectivity() {
    print_status "Testing connectivity to hosts..."
    
    local ping_cmd="ansible all -i $INVENTORY -m ping"
    if [[ -n "$LIMIT" ]]; then
        ping_cmd="$ping_cmd --limit $LIMIT"
    fi
    
    if eval "$ping_cmd" &> /dev/null; then
        print_success "Connectivity test passed."
    else
        print_warning "Some hosts may not be reachable. Continuing anyway..."
        print_warning "Run '$ping_cmd' manually to check connectivity."
    fi
}

# Function to run the playbook
run_playbook() {
    print_status "Starting deployment..."
    
    # Build ansible-playbook command
    local cmd="ansible-playbook -i $INVENTORY $PLAYBOOK"
    
    if [[ -n "$LIMIT" ]]; then
        cmd="$cmd --limit $LIMIT"
    fi
    
    if [[ -n "$TAGS" ]]; then
        cmd="$cmd --tags $TAGS"
    fi
    
    if [[ -n "$SKIP_TAGS" ]]; then
        cmd="$cmd --skip-tags $SKIP_TAGS"
    fi
    
    if [[ "$CHECK_MODE" == true ]]; then
        cmd="$cmd --check"
    fi
    
    if [[ -n "$VERBOSE" ]]; then
        cmd="$cmd $VERBOSE"
    fi
    
    print_status "Running: $cmd"
    
    # Execute the command
    if eval "$cmd"; then
        print_success "Deployment completed successfully!"
    else
        print_error "Deployment failed!"
        exit 1
    fi
}

# Function to show summary
show_summary() {
    print_status "Deployment Summary:"
    echo "  Inventory: $INVENTORY"
    echo "  Playbook: $PLAYBOOK"
    if [[ -n "$LIMIT" ]]; then
        echo "  Limited to: $LIMIT"
    fi
    if [[ -n "$TAGS" ]]; then
        echo "  Tags: $TAGS"
    fi
    if [[ -n "$SKIP_TAGS" ]]; then
        echo "  Skip tags: $SKIP_TAGS"
    fi
    if [[ "$CHECK_MODE" == true ]]; then
        echo "  Mode: Check (dry run)"
    fi
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -i|--inventory)
            INVENTORY="$2"
            shift 2
            ;;
        -l|--limit)
            LIMIT="$2"
            shift 2
            ;;
        -t|--tags)
            TAGS="$2"
            shift 2
            ;;
        -s|--skip-tags)
            SKIP_TAGS="$2"
            shift 2
            ;;
        -c|--check)
            CHECK_MODE=true
            shift
            ;;
        -v|--verbose)
            if [[ "$2" =~ ^-v+ ]]; then
                VERBOSE="$2"
                shift 2
            else
                VERBOSE="-v"
                shift
            fi
            ;;
        -h|--help)
            show_usage
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            show_usage
            exit 1
            ;;
    esac
done

# Main execution
main() {
    echo "==================================="
    echo "Web Hosting Deployment Script"
    echo "==================================="
    
    check_prerequisites
    validate_inventory
    show_summary
    
    # Ask for confirmation unless in check mode
    if [[ "$CHECK_MODE" != true ]]; then
        echo ""
        read -p "Continue with deployment? (y/N): " -n 1 -r
        echo ""
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_status "Deployment cancelled."
            exit 0
        fi
    fi
    
    test_connectivity
    run_playbook
    
    echo ""
    print_success "All done! Your web servers should now be ready."
    print_status "Check the following URLs to verify deployment:"
    
    # Extract domains from inventory and show URLs
    if command -v yq &> /dev/null; then
        yq eval '.all.children.webservers.hosts | keys[]' "$INVENTORY" 2>/dev/null | while read -r host; do
            ssl_enabled=$(yq eval ".all.children.webservers.hosts[\"$host\"].use_ssl // false" "$INVENTORY" 2>/dev/null)
            if [[ "$ssl_enabled" == "true" ]]; then
                echo "  https://$host"
            else
                echo "  http://$host"
            fi
        done
    else
        print_status "Install 'yq' to automatically display URLs for verification."
    fi
}

# Run main function
main