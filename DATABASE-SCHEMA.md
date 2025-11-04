# HydroScan Database Schema Reference

## Quick Overview

### 14 Core Tables

| Table | Purpose | Key Features |
|-------|---------|--------------|
| `organizations` | Multi-tenant orgs | Settings as JSONB |
| `users` | User profiles | Roles: admin/technician/viewer |
| `organization_invitations` | Team invites | Token-based, 7-day expiry |
| `devices` | IoT devices | Status, calibration, health metrics |
| `sensor_readings` | Time-series data | pH, turbidity, TDS, temp, contamination |
| `alerts` | Notifications | Severity levels, resolution tracking |
| `alert_rules` | Custom rules | JSONB conditions, multi-channel |
| `alert_templates` | Pre-defined alerts | Global and org-specific |
| `calibration_logs` | Calibration history | Audit trail for sensor adjustments |
| `maintenance_logs` | Maintenance records | Scheduled and performed maintenance |
| `api_keys` | API access | Hashed keys, permissions, expiry |
| `audit_logs` | Activity tracking | Complete audit trail |
| `firmware_versions` | OTA updates | Version management, rollback support |
| `device_commands` | Remote control | Command queue, status tracking |

## Table Relationships

```
organizations
  ├── users (many)
  ├── organization_invitations (many)
  ├── devices (many)
  ├── alert_rules (many)
  ├── alert_templates (many)
  ├── api_keys (many)
  └── audit_logs (many)

devices
  ├── sensor_readings (many)
  ├── alerts (many)
  ├── calibration_logs (many)
  ├── maintenance_logs (many)
  └── device_commands (many)

users
  ├── organization (one)
  ├── created_invitations (many)
  ├── performed_calibrations (many)
  ├── performed_maintenance (many)
  └── issued_commands (many)
```

## User Roles & Permissions

### Admin
- Full organization management
- User management
- Device CRUD operations
- Alert rule configuration
- API key management
- Audit log access
- Firmware management

### Technician
- View organization data
- Device CRUD operations
- Sensor calibration
- Maintenance logging
- Device commands
- Alert resolution

### Viewer
- Read-only access
- View devices
- View sensor data
- View alerts
- View dashboards

## Automatic Features

### On User Signup
1. User profile created in `users` table
2. Default organization created (if first user)
3. User assigned as admin of new org

### On Sensor Reading Insert
1. Device `last_seen_at` updated
2. Device status set to 'online'
3. Thresholds checked automatically
4. Alerts created if thresholds exceeded

### On Record Update
- `updated_at` timestamp auto-updated
- Audit log entry created (optional)

## Alert Thresholds (Auto-Generated)

| Parameter | Threshold | Severity |
|-----------|-----------|----------|
| pH | < 6.0 or > 9.0 | Critical |
| pH | < 6.5 or > 8.5 | High |
| Turbidity | > 10 NTU | Critical |
| Turbidity | > 7 NTU | High |
| Turbidity | > 5 NTU | Medium |
| TDS | > 1000 ppm | Critical |
| TDS | > 750 ppm | High |
| TDS | > 500 ppm | Medium |
| Contamination Score | > 90 | Critical |
| Contamination Score | > 80 | High |
| Contamination Score | > 70 | Medium |

## Indexes

### Performance Optimized
- `sensor_readings(device_id, timestamp DESC)` - Fast time-series queries
- `alerts(device_id, created_at DESC)` - Quick alert retrieval
- `audit_logs(organization_id, timestamp DESC)` - Efficient audit queries

## Data Types

### JSONB Fields
- `organizations.settings` - Org configuration
- `users.preferences` - User preferences
- `devices.calibration_offset` - Sensor calibration values
- `devices.device_config` - Device configuration
- `devices.health_metrics` - Device health data
- `alert_rules.conditions` - Alert rule logic
- `alert_rules.notification_channels` - Notification config
- `alert_templates.template_config` - Template settings
- `calibration_logs.calibration_data` - Calibration values
- `api_keys.permissions` - API permissions array
- `audit_logs.details` - Event details
- `device_commands.parameters` - Command parameters
- `device_commands.response` - Command response

## Common Queries

### Get Device with Latest Reading
```sql
SELECT d.*, 
       sr.ph, sr.turbidity, sr.tds, sr.temperature,
       sr.timestamp as last_reading_at
FROM devices d
LEFT JOIN LATERAL (
  SELECT * FROM sensor_readings 
  WHERE device_id = d.id 
  ORDER BY timestamp DESC 
  LIMIT 1
) sr ON true
WHERE d.organization_id = 'your-org-id';
```

### Get Unresolved Alerts
```sql
SELECT a.*, d.name as device_name
FROM alerts a
JOIN devices d ON a.device_id = d.id
WHERE d.organization_id = 'your-org-id'
  AND a.resolved = false
ORDER BY a.created_at DESC;
```

### Get Device Statistics (24h)
```sql
SELECT * FROM get_device_statistics('device-id', 24);
```

## Security

### Row Level Security (RLS)
- Enabled on all tables
- Organization-based isolation
- Role-based access control
- Automatic policy enforcement

### API Keys
- SHA-256 hashed
- Prefix: `hsk_`
- Permissions stored as JSONB array
- Expiry and revocation support

## Maintenance

### Data Retention
```sql
-- Clean up old sensor readings (90 days)
SELECT cleanup_old_sensor_readings();
```

### Manual Cleanup
```sql
-- Delete readings older than custom period
DELETE FROM sensor_readings 
WHERE created_at < NOW() - INTERVAL '180 days';
```

## Migration Files

1. **01_initial_schema.sql** - All table definitions
2. **02_rls_policies.sql** - Security policies
3. **03_functions_triggers.sql** - Automation logic
4. **04_seed_data.sql** - Initial data

See `supabase/migrations/README.md` for detailed migration guide.
