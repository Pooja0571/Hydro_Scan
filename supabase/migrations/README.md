# HydroScan Database Migrations

Complete database schema for the HydroScan water quality monitoring platform.

## Migration Files

### 01_initial_schema.sql
Creates all database tables:
- **organizations** - Multi-tenant organization management
- **users** - User profiles extending auth.users
- **organization_invitations** - Team invitation system
- **devices** - IoT device registry
- **sensor_readings** - Time-series sensor data
- **alerts** - Alert notifications
- **alert_rules** - Custom alert rule definitions
- **alert_templates** - Pre-defined alert templates
- **calibration_logs** - Sensor calibration history
- **maintenance_logs** - Device maintenance records
- **api_keys** - API key management
- **audit_logs** - System audit trail
- **firmware_versions** - Firmware version management
- **device_commands** - Remote device command queue

### 02_rls_policies.sql
Implements Row Level Security (RLS) policies:
- Organization-based data isolation
- Role-based access control (admin, technician, viewer)
- Secure multi-tenant architecture
- Granular permissions for all tables

### 03_functions_triggers.sql
Database functions and triggers:
- **handle_new_user()** - Auto-create user profile on signup
- **update_updated_at_column()** - Auto-update timestamps
- **create_audit_log()** - Audit logging helper
- **create_default_organization()** - Auto-create org for new users
- **check_sensor_thresholds()** - Auto-generate alerts from sensor data
- **update_device_last_seen()** - Track device online status
- **generate_api_key()** - API key generation
- **cleanup_old_sensor_readings()** - Data retention management
- **get_device_statistics()** - Device analytics

### 04_seed_data.sql
Initial seed data:
- 8 global alert templates
- 5 firmware versions
- Permission grants

## How to Apply Migrations

### Option 1: Supabase Dashboard (Recommended)

1. Go to your Supabase project dashboard
2. Navigate to **SQL Editor**
3. Create a new query
4. Copy and paste each migration file in order (01, 02, 03, 04)
5. Run each migration

### Option 2: Supabase CLI

```bash
# Install Supabase CLI
npm install -g supabase

# Login to Supabase
supabase login

# Link to your project
supabase link --project-ref your-project-ref

# Push migrations
supabase db push
```

### Option 3: Manual SQL Execution

Run each SQL file in order through your preferred PostgreSQL client.

## Database Schema Overview

### Core Tables

**organizations**
- Multi-tenant organization management
- Settings stored as JSONB

**users**
- Extends Supabase auth.users
- Roles: admin, technician, viewer
- Organization membership

**devices**
- IoT device registry
- Status tracking (online, offline, maintenance, error)
- Calibration settings
- Health metrics

**sensor_readings**
- Time-series sensor data
- pH, turbidity, TDS, temperature
- AI contamination scores
- Indexed for fast queries

**alerts**
- Real-time alert notifications
- Severity levels: low, medium, high, critical
- Resolution tracking

### Security Features

- **Row Level Security (RLS)** on all tables
- **Organization-based isolation** - Users only see their org's data
- **Role-based permissions** - Admin, technician, viewer roles
- **Audit logging** - Complete activity tracking
- **API key management** - Secure API access

### Automatic Features

- **Auto-create user profiles** on signup
- **Auto-create organization** for first-time users
- **Auto-generate alerts** based on sensor thresholds
- **Auto-update device status** from sensor readings
- **Auto-update timestamps** on record changes

## Data Retention

- Sensor readings: 90 days (configurable via cleanup function)
- Audit logs: Indefinite
- Alerts: Indefinite (can be archived)

## Indexes

Optimized indexes for:
- Sensor readings by device and timestamp
- Alerts by device and creation time
- Audit logs by organization and timestamp

## Customization

### Adjust Alert Thresholds

Edit the `check_sensor_thresholds()` function in `03_functions_triggers.sql`:

```sql
-- Example: Change pH threshold
IF NEW.ph < 6.0 OR NEW.ph > 9.0 THEN
  -- Your custom logic
END IF;
```

### Add Custom Tables

Create new migration files with sequential numbers:
```
05_custom_feature.sql
06_another_feature.sql
```

### Modify Data Retention

Adjust the cleanup function:

```sql
-- Change retention period
DELETE FROM public.sensor_readings
WHERE created_at < NOW() - INTERVAL '180 days'; -- 180 days instead of 90
```

## Troubleshooting

### "relation already exists"
- Tables already created. Safe to ignore or drop tables first.

### "permission denied"
- Ensure you're using a database admin account
- Check RLS policies are correctly configured

### "function does not exist"
- Run migrations in order (01, 02, 03, 04)
- Ensure all previous migrations completed successfully

## Support

For issues or questions:
1. Check migration logs in Supabase dashboard
2. Review RLS policies if data access issues occur
3. Verify user roles are correctly assigned
