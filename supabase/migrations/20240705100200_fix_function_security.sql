/*
# [Function Security Update]
This migration updates existing PostgreSQL functions to enhance security by setting a fixed `search_path`. This mitigates potential risks associated with mutable search paths, as highlighted in the security advisory.

## Query Description:
This operation alters two existing functions (`get_device_health_status` and `get_overall_system_status`) to explicitly set their `search_path` to `public`. This is a non-destructive security enhancement and has no impact on existing data. It ensures that the functions resolve object names (tables, types, etc.) in a predictable and secure manner, preventing potential hijacking or unauthorized data access through search path manipulation.

## Metadata:
- Schema-Category: "Safe"
- Impact-Level: "Low"
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Functions affected:
  - `public.get_device_health_status(uuid)`
  - `public.get_overall_system_status()`

## Security Implications:
- RLS Status: Not applicable to function definitions.
- Policy Changes: No
- Auth Requirements: Requires permissions to alter functions.
- This change directly addresses the 'Function Search Path Mutable' security warning.

## Performance Impact:
- Indexes: None
- Triggers: None
- Estimated Impact: Negligible. This is a metadata change for function execution context.
*/

-- Update get_device_health_status function
create or replace function public.get_device_health_status(p_device_id uuid)
returns device_health_status
language plpgsql
security definer set search_path = public
as $$
declare
  last_reading record;
  last_heartbeat record;
  health_status device_health_status;
begin
  -- Get the most recent sensor reading
  select * into last_reading
  from public.sensor_readings
  where device_id = p_device_id
  order by timestamp desc
  limit 1;

  -- Get the most recent heartbeat
  select * into last_heartbeat
  from public.device_heartbeats
  where device_id = p_device_id
  order by timestamp desc
  limit 1;

  health_status.device_id := p_device_id;
  health_status.last_seen := coalesce(last_heartbeat.timestamp, last_reading.timestamp);
  health_status.battery_level := coalesce(last_reading.battery_level, last_heartbeat.battery_level);
  health_status.wifi_signal_strength := coalesce(last_reading.signal_strength, last_heartbeat.signal_strength);
  health_status.status := 'offline'; -- Default status

  if health_status.last_seen is not null and health_status.last_seen > now() - interval '15 minutes' then
    health_status.status := 'online';
  end if;

  if health_status.battery_level is not null and health_status.battery_level < 20 then
    health_status.status := 'error'; -- Or a specific status for low battery
  end if;

  return health_status;
end;
$$;

-- Update get_overall_system_status function
create or replace function public.get_overall_system_status()
returns overall_status
language plpgsql
security definer set search_path = public
as $$
declare
  status_summary overall_status;
  total_devices int;
  online_devices int;
  active_alerts int;
begin
  select count(*) into total_devices from public.devices where is_active = true;
  select count(*) into online_devices from public.devices where status = 'online' and is_active = true;
  select count(*) into active_alerts from public.alerts where is_resolved = false;

  status_summary.total_devices := total_devices;
  status_summary.online_devices := online_devices;
  status_summary.active_alerts := active_alerts;
  
  if active_alerts > 10 or (total_devices > 0 and (online_devices::float / total_devices) < 0.5) then
    status_summary.system_status := 'critical';
  elsif active_alerts > 0 or (total_devices > 0 and (online_devices::float / total_devices) < 0.8) then
    status_summary.system_status := 'warning';
  else
    status_summary.system_status := 'operational';
  end if;

  return status_summary;
end;
$$;
