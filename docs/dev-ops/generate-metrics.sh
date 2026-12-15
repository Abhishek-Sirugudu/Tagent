#!/bin/bash

# Prometheus Mock Metrics Generator Script
# Purpose: Generate mock Prometheus-format metrics for Node Exporter's textfile collector
# Author: AI Agent
# Usage: ./generate-metrics.sh

# Metrics file path
METRICS_FILE="/tmp/custom_metrics.prom"

# Function to generate a random integer (macOS compatible)
generate_random() {
    local min=$1
    local max=$2
    echo $(( RANDOM % (max - min + 1) + min ))
}

# Function to generate a random decimal
generate_random_decimal() {
    local min=$1
    local max=$2
    local decimal_places=${3:-2}
    # Convert decimals to integers for calculation
    local min_int=$(echo "$min * 100" | bc | cut -d. -f1)
    local max_int=$(echo "$max * 100" | bc | cut -d. -f1)
    local random_int=$(generate_random $min_int $max_int)
    echo "scale=$decimal_places; $random_int/100" | bc
}

# Check whether required commands exist
check_dependencies() {
    local missing_deps=()
    
    command -v bc >/dev/null 2>&1 || missing_deps+=("bc")
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        echo "❌ Missing required command(s): ${missing_deps[*]}"
        echo "Please install the missing command(s) and try again"
        exit 1
    fi
    
    echo "✅ Dependency check passed"
}

# Initial check
echo "=== Prometheus Mock Metrics Generator ==="
echo "Start time: $(date)"
echo "Metrics file path: $METRICS_FILE"
check_dependencies

# Generate mock metrics
generate_metrics() {
    cat > $METRICS_FILE << EOF
# HELP http_server_requests_seconds HTTP request response time
# TYPE http_server_requests_seconds histogram
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order",le="0.001"} $(generate_random 50 100)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order",le="0.01"} $(generate_random 100 300)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order",le="0.1"} $(generate_random 300 800)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order",le="1.0"} $(generate_random 800 1200)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order",le="+Inf"} $(generate_random 1200 1500)
http_server_requests_seconds_sum{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order"} $(generate_random_decimal 5 50)
http_server_requests_seconds_count{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order"} $(generate_random 1000 5000)

http_server_requests_seconds_bucket{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress",le="0.001"} $(generate_random 100 200)
http_server_requests_seconds_bucket{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress",le="0.01"} $(generate_random 200 500)
http_server_requests_seconds_bucket{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress",le="0.1"} $(generate_random 500 1000)
http_server_requests_seconds_bucket{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress",le="1.0"} $(generate_random 1000 1500)
http_server_requests_seconds_bucket{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress",le="+Inf"} $(generate_random 1500 2000)
http_server_requests_seconds_sum{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress"} $(generate_random_decimal 2 20)
http_server_requests_seconds_count{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress"} $(generate_random 2000 8000)

http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create",le="0.001"} $(generate_random 30 80)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create",le="0.01"} $(generate_random 80 200)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create",le="0.1"} $(generate_random 200 500)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create",le="1.0"} $(generate_random 500 800)
http_server_requests_seconds_bucket{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create",le="+Inf"} $(generate_random 800 1000)
http_server_requests_seconds_sum{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create"} $(generate_random_decimal 3 30)
http_server_requests_seconds_count{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create"} $(generate_random 500 2000)

# HELP http_server_requests_seconds_max HTTP request maximum response time
# TYPE http_server_requests_seconds_max gauge
http_server_requests_seconds_max{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/lock_market_pay_order"} $(generate_random_decimal 0.1 2.5)
http_server_requests_seconds_max{exception="None",method="GET",outcome="SUCCESS",status="200",uri="/api/v1/group_buy/progress"} $(generate_random_decimal 0.05 1.8)
http_server_requests_seconds_max{exception="None",method="POST",outcome="SUCCESS",status="200",uri="/api/v1/team/create"} $(generate_random_decimal 0.08 2.0)

# HELP jvm_memory_used_bytes JVM memory used
# TYPE jvm_memory_used_bytes gauge
jvm_memory_used_bytes{area="heap",id="PS Eden Space"} $(generate_random 100000000 500000000)
jvm_memory_used_bytes{area="heap",id="PS Old Gen"} $(generate_random 200000000 800000000)
jvm_memory_used_bytes{area="heap",id="PS Survivor Space"} $(generate_random 10000000 50000000)
jvm_memory_used_bytes{area="nonheap",id="Metaspace"} $(generate_random 50000000 150000000)
jvm_memory_used_bytes{area="nonheap",id="Code Cache"} $(generate_random 20000000 80000000)

# HELP jvm_memory_max_bytes JVM memory maximum
# TYPE jvm_memory_max_bytes gauge
jvm_memory_max_bytes{area="heap",id="PS Eden Space"} 715653120
jvm_memory_max_bytes{area="heap",id="PS Old Gen"} 1431655765
jvm_memory_max_bytes{area="heap",id="PS Survivor Space"} 71565312
jvm_memory_max_bytes{area="nonheap",id="Metaspace"} -1
jvm_memory_max_bytes{area="nonheap",id="Code Cache"} 251658240

# HELP jvm_gc_pause_seconds GC pause duration
# TYPE jvm_gc_pause_seconds histogram
jvm_gc_pause_seconds_bucket{action="end of minor GC",cause="Allocation Failure",le="0.001"} $(generate_random 10 50)
jvm_gc_pause_seconds_bucket{action="end of minor GC",cause="Allocation Failure",le="0.01"} $(generate_random 50 150)
jvm_gc_pause_seconds_bucket{action="end of minor GC",cause="Allocation Failure",le="0.1"} $(generate_random 150 300)
jvm_gc_pause_seconds_bucket{action="end of minor GC",cause="Allocation Failure",le="+Inf"} $(generate_random 300 400)
jvm_gc_pause_seconds_sum{action="end of minor GC",cause="Allocation Failure"} $(generate_random_decimal 0.5 5.0)
jvm_gc_pause_seconds_count{action="end of minor GC",cause="Allocation Failure"} $(generate_random 300 400)

# HELP system_cpu_usage System CPU usage
# TYPE system_cpu_usage gauge
system_cpu_usage $(generate_random_decimal 0.1 0.8)

# HELP process_cpu_usage Process CPU usage
# TYPE process_cpu_usage gauge
process_cpu_usage $(generate_random_decimal 0.05 0.6)

# HELP jvm_threads_live JVM live thread count
# TYPE jvm_threads_live gauge
jvm_threads_live $(generate_random 20 80)

# HELP jvm_threads_peak JVM peak thread count
# TYPE jvm_threads_peak gauge
jvm_threads_peak $(generate_random 80 150)

# HELP group_buy_active_teams Number of active group-buy teams
# TYPE group_buy_active_teams gauge
group_buy_active_teams $(generate_random 10 100)

# HELP group_buy_completed_teams Number of completed group-buy teams
# TYPE group_buy_completed_teams counter
group_buy_completed_teams $(generate_random 500 2000)

# HELP market_pay_orders_total Total marketing payment orders
# TYPE market_pay_orders_total counter
market_pay_orders_total{status="CREATE"} $(generate_random 100 500)
market_pay_orders_total{status="PAID"} $(generate_random 800 3000)
market_pay_orders_total{status="CANCEL"} $(generate_random 50 200)

# HELP group_buy_participants Number of group-buy participants
# TYPE group_buy_participants gauge
group_buy_participants $(generate_random 50 500)

# HELP database_connections_active Number of active database connections
# TYPE database_connections_active gauge
database_connections_active{pool="HikariPool-1"} $(generate_random 5 20)

# HELP database_connections_max Maximum database connections
# TYPE database_connections_max gauge
database_connections_max{pool="HikariPool-1"} 20

# HELP redis_connections_active Number of active Redis connections
# TYPE redis_connections_active gauge
redis_connections_active $(generate_random 2 10)

# HELP application_ready_time Application startup time
# TYPE application_ready_time gauge
application_ready_time{main_application_class="cn.tagent.dev.tech.Application"} $(generate_random_decimal 8.0 15.0)
EOF

    # Set file permissions so Node Exporter can read it
    chmod 644 $METRICS_FILE
    
    # Verify the file was created successfully
    if [ -f "$METRICS_FILE" ]; then
        echo "$(date): ✅ Generated metrics to $METRICS_FILE with proper permissions"
        echo "$(date): File size: $(ls -lh $METRICS_FILE | awk '{print $5}')"
    else
        echo "$(date): ❌ Failed to create metrics file"
        return 1
    fi
}

# Signal handler function
cleanup() {
    echo ""
    echo "$(date): 🛑 Stop signal received, cleaning up..."
    if [ -f "$METRICS_FILE" ]; then
        echo "$(date): 🗑️  Removing metrics file: $METRICS_FILE"
        rm -f "$METRICS_FILE"
    fi
    echo "$(date): ✅ Cleanup complete, script stopped"
    exit 0
}

# Register signal handlers
trap cleanup SIGINT SIGTERM

echo ""
echo "🚀 Starting mock metrics generation..."
echo "💡 Press Ctrl+C to stop the script"
echo "📊 Metrics update interval: 15s"
echo ""

# Continuously generate metrics
while true; do
    if generate_metrics; then
        echo "$(date): 📈 Metrics updated successfully"
    else
        echo "$(date): ⚠️  Failed to update metrics"
    fi
    sleep 15  # Update every 15 seconds
done