-- HydroScan Seed Data
-- Migration 04: Initial Seed Data

-- =============================================
-- GLOBAL ALERT TEMPLATES
-- =============================================
INSERT INTO public.alert_templates (name, description, template_config, is_global) VALUES
('High pH Alert', 'Alert when pH exceeds safe levels', 
 '{"condition": {"parameter": "ph", "operator": ">", "value": 8.5}, "severity": "high"}'::jsonb, TRUE),
 
('Low pH Alert', 'Alert when pH is below safe levels',
 '{"condition": {"parameter": "ph", "operator": "<", "value": 6.5}, "severity": "high"}'::jsonb, TRUE),
 
('High Turbidity', 'Alert for elevated turbidity levels',
 '{"condition": {"parameter": "turbidity", "operator": ">", "value": 5}, "severity": "medium"}'::jsonb, TRUE),
 
('High TDS', 'Alert for high total dissolved solids',
 '{"condition": {"parameter": "tds", "operator": ">", "value": 500}, "severity": "medium"}'::jsonb, TRUE),
 
('Critical Contamination', 'Alert for critical contamination levels',
 '{"condition": {"parameter": "contamination_score", "operator": ">", "value": 80}, "severity": "critical"}'::jsonb, TRUE),
 
('Device Offline', 'Alert when device goes offline',
 '{"condition": {"parameter": "status", "operator": "=", "value": "offline"}, "severity": "high"}'::jsonb, TRUE),
 
('Low Battery', 'Alert for low battery levels',
 '{"condition": {"parameter": "battery_level", "operator": "<", "value": 20}, "severity": "medium"}'::jsonb, TRUE),
 
('Maintenance Due', 'Alert when maintenance is due',
 '{"condition": {"parameter": "next_maintenance_at", "operator": "<", "value": "now"}, "severity": "low"}'::jsonb, TRUE)
ON CONFLICT DO NOTHING;

-- =============================================
-- FIRMWARE VERSIONS
-- =============================================
INSERT INTO public.firmware_versions (version, release_notes, is_stable, min_compatible_version) VALUES
('1.0.0', 'Initial release', TRUE, '1.0.0'),
('1.5.0', 'Added MQTT support and improved sensor accuracy', TRUE, '1.0.0'),
('2.0.0', 'Major update: New calibration system, OTA updates', TRUE, '1.5.0'),
('2.1.0', 'Bug fixes and performance improvements', TRUE, '2.0.0'),
('2.2.0-beta', 'Beta: AI-powered anomaly detection', FALSE, '2.0.0')
ON CONFLICT DO NOTHING;

-- =============================================
-- GRANT PERMISSIONS
-- =============================================
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO anon, authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO anon, authenticated;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO anon, authenticated;
