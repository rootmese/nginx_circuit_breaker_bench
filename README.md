# nginx_circuit_breaker

A **dynamic NGINX module** that implements a circuit‑breaker / traction‑control mechanism to protect upstream services from overload, cascading failures, and degraded performance.

---

## Overview

The module tracks request and error rates in a sliding time window per configurable zone. Based on configurable thresholds it can:
- Allow traffic normally (healthy state)
- Emit warning headers or rate‑limit a percentage of traffic (warning state)
- Return **429 Too Many Requests** (critical state)
- Return **503 Service Unavailable** (emergency state)
- Gradually restore traffic once the error rate improves (recovery).

---

## Key Features

- **Lock‑free atomic counters** – zero‑copy shared memory across all NGINX workers.
- **Per‑zone metrics** – isolate traffic statistics per upstream/service.
- Configurable **sliding window** (1 s – 3600 s) with bucket rotation.
- Adjustable **warning, critical, emergency** thresholds.
- Optional **rate‑limit** on the warning state (e.g., drop 30%).
- Built‑in **status endpoint** (`/traction/status`) for live metrics.
- Minimal CPU & memory footprint, suitable for production.

---

## Installation

The repository does not contain a Makefile. Build the module from the NGINX source tree:

```bash
# Clone the repository
git clone https://github.com/rootmese/nginx_circuit_breaker.git
cd nginx_circuit_breaker

# Download NGINX source (example version 1.27.0)
wget http://nginx.org/download/nginx-1.27.0.tar.gz
tar xf nginx-1.27.0.tar.gz
cd nginx-1.27.0

# Configure with the dynamic module
./configure --add-dynamic-module=../nginx_circuit_breaker
make modules
```
---

## Test Harness Configuration

The test harness (`traction_test.tcl`) exposes a few tunable variables at the top of the script:

```tcl
set ::max_active_requests 100   ;# Maximum concurrent HTTP requests (default: 100)
```

- **Purpose** – limits the number of simultaneous requests sent to the target endpoint, preventing an accidental DoS when the endpoint is slow or unresponsive.
- **Adjustability** – you can change this value directly in the script or via the GUI (e.g., add a scale widget) to suit your testing needs.
- The limiter is enforced in `make_request` before a new request is issued.

Feel free to tune this value based on the capacity of the system under test.

Copy the generated `ngx_http_traction_control_module.so` to a directory listed in `load_module` (e.g., `/etc/nginx/modules`).

Add to `nginx.conf`:

```nginx
load_module modules/ngx_http_traction_control_module.so;
```

---

## Basic Configuration Example

```nginx
http {
    # Declare zones (name, size, optional window seconds)
    traction_zone api_backend 1m window=60;
    traction_zone pay_backend 1m window=120;

    server {
        # API endpoint with warning‑state rate‑limit of 30%
        location /api {
            traction_control zone=api_backend;
            traction_warning_threshold 80;   # warning when error_rate >= 80%
            traction_critical_threshold 50;  # critical when error_rate >= 50%
            traction_emergency_threshold 20; # emergency when error_rate >= 20%
            traction_warning_action rate_limit=30%;
            proxy_pass http://api_upstream;
        }

        # Payments endpoint – default behaviour (only warning headers)
        location /payments {
            traction_control zone=pay_backend;
            proxy_pass http://pay_upstream;
        }

        # Status endpoint (protected – only localhost in this example)
        location = /traction/status {
            traction_status zone=api_backend;
            allow 127.0.0.1;
            deny all;
        }
    }
}
```

---

## License

Distributed under the **GNU Lesser General Public License v3.0 (LGPL‑3.0)**. See the `LICENSE` file for full terms.

---

## Support & Contributions

For questions, issues, or contributions, please open an issue on the GitHub repository or contact the maintainer at **agsilveira.7@gmail.com**.
