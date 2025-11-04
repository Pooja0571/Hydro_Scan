/*
# [FIX & SECURITY] Create Missing Type and Secure Functions
[This migration script corrects a dependency issue by creating the 'device_health_status' type if it does not exist. It then re-applies the security update to relevant functions by setting a secure 'search_path'. This resolves the 'type does not exist' error from the previous migration.]

## Query Description: [This operation is safe and corrective. It first checks for the existence of the 'device_health_status' type and creates it only if missing. It then updates three functions to enhance security by explicitly setting their search path, which prevents potential unauthorized code execution. There is no risk to existing data.]

## Metadata:
- Schema-Category: ["Structural", "Safe"]
- Impact-Level: ["Low"]
- Requires-Backup: false
- Reversible: true

## Structure Details:
- Types: Creates 'device_health_status' if not present.
- Functions: Updates 'get_device_health_summary', 'get_system_overview_stats', 'analyze_contamination_event'.

## Security Implications:
- RLS Status: [No Change]
- Policy Changes: [No]
- Auth Requirements: [Admin]
- Mitigates: 'Function Search Path Mutable' warning by setting a secure search_path for the functions.

## Performance Impact:
- Indexes: [No Change]
- Triggers: [No Change]
- Estimated Impact: [Negligible. Function definitions are updated without impacting query performance.]
*/

-- Create the device_health_status type if it doesn't already exist
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'device_health_status') THEN
        CREATE TYPE public.device_health_status AS ENUM ('healthy', 'warning', 'error', 'critical');
    END IF;
END$$;

-- Re-apply function updates with the type now guaranteed to exist

-- Function: get_device_health_summary
CREATE OR REPLACE FUNCTION public.get_device_health_summary()
RETURNS TABLE(device_id uuid, device_name text, health_status public.device_health_status, last_heartbeat timestamp with time zone, issues text[])
LANGUAGE plpgsql
AS $$
BEGIN
  SET search_path = '';
  RETURN QUERY
  SELECT
      d.id as device_id,
      d.name as device_name,
      CASE
          WHEN d.last_seen IS NULL OR d.last_seen < (now() - interval '1 hour') THEN 'error'::public.device_health_status
          WHEN d.status = 'maintenance' THEN 'warning'::public.device_health_status
          WHEN d.battery_level IS NOT NULL AND d.battery_level < 20 THEN 'warning'::public.device_health_status
          ELSE 'healthy'::public.device_health_status
      END as health_status,
      d.last_seen as last_heartbeat,
      ARRAY(
          SELECT issue FROM (
              SELECT 'Offline' as issue WHERE d.last_seen IS NULL OR d.last_seen < (now() - interval '1 hour')
              UNION ALL
              SELECT 'Low Battery' WHERE d.battery_level IS NOT NULL AND d.battery_level < 20
              UNION ALL
              SELECT 'Maintenance Mode' WHERE d.status = 'maintenance'
          ) as issues
      ) as issues
  FROM public.devices d;
END;
$$;

-- Function: get_system_overview_stats
CREATE OR REPLACE FUNCTION public.get_system_overview_stats()
RETURNS TABLE(metric text, value jsonb)
LANGUAGE plpgsql
AS $$
BEGIN
    SET search_path = '';
    RETURN QUERY
    SELECT
        'total_devices' as metric,
        jsonb_build_object('value', count(*)) as value
    FROM public.devices
    UNION ALL
    SELECT
        'online_devices' as metric,
        jsonb_build_object('value', count(*)) as value
    FROM public.devices
    WHERE status = 'online'
    UNION ALL
    SELECT
        'active_alerts' as metric,
        jsonb_build_object('value', count(*)) as value
    FROM public.alerts
    WHERE is_resolved = false
    UNION ALL
    SELECT
        'avg_water_quality' as metric,
        jsonb_build_object('value', COALESCE(avg(100 - contamination_score), 100)) as value
    FROM public.sensor_readings
    WHERE timestamp > now() - interval '24 hours';
END;
$$;

-- Function: analyze_contamination_event
CREATE OR REPLACE FUNCTION public.analyze_contamination_event(p_reading_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
AS $$
DECLARE
    reading_data record;
    analysis_result jsonb;
    prompt text;
    gemini_api_key text;
BEGIN
    SET search_path = '';

    SELECT value INTO gemini_api_key FROM private.secrets WHERE key = 'GEMINI_API_KEY';
    IF gemini_api_key IS NULL THEN
        RETURN jsonb_build_object('error', 'Gemini API key not configured in private.secrets table.');
    END IF;

    SELECT * INTO reading_data FROM public.sensor_readings WHERE id = p_reading_id;
    IF reading_data IS NULL THEN
        RETURN jsonb_build_object('error', 'Sensor reading not found.');
    END IF;

    prompt := format(
        'Analyze the following water quality sensor data and provide a concise, one-sentence summary of the potential contamination cause. Data: pH=%s, Turbidity=%s NTU, TDS=%s ppm, Temperature=%s°C. Contamination Score: %s%%. Focus on likely causes for these specific values.',
        reading_data.ph,
        reading_data.turbidity,
        reading_data.tds,
        reading_data.temperature,
        reading_data.contamination_score
    );

    SELECT
        net.http_post(
            url := 'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=' || gemini_api_key,
            headers := '{"Content-Type": "application/json"}',
            body := jsonb_build_object(
                'contents', jsonb_build_array(
                    jsonb_build_object(
                        'parts', jsonb_build_array(
                            jsonb_build_object('text', prompt)
                        )
                    )
                )
            )
        )
    INTO analysis_result
    FROM net.http_request_queue;

    RETURN analysis_result;
EXCEPTION
    WHEN others THEN
        RETURN jsonb_build_object('error', SQLERRM);
END;
$$;
