-- HydroScan Database Functions and Triggers
-- Migration 03: Functions and Triggers

-- =============================================
-- FUNCTION: Handle new user signup
-- =============================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.users (id, email, full_name, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(NEW.raw_user_meta_data->>'full_name', ''),
    COALESCE(NEW.raw_user_meta_data->>'role', 'viewer')
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger for new user creation
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- =============================================
-- FUNCTION: Update updated_at timestamp
-- =============================================
CREATE OR REPLACE FUNCTION public.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply to all tables with updated_at
CREATE TRIGGER update_organizations_updated_at
  BEFORE UPDATE ON public.organizations
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_users_updated_at
  BEFORE UPDATE ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_devices_updated_at
  BEFORE UPDATE ON public.devices
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_alert_rules_updated_at
  BEFORE UPDATE ON public.alert_rules
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

CREATE TRIGGER update_alert_templates_updated_at
  BEFORE UPDATE ON public.alert_templates
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

-- =============================================
-- FUNCTION: Create audit log entry
-- =============================================
CREATE OR REPLACE FUNCTION public.create_audit_log(
  p_action TEXT,
  p_resource_type TEXT,
  p_resource_id UUID,
  p_details JSONB DEFAULT '{}'
)
RETURNS VOID AS $$
DECLARE
  v_org_id UUID;
BEGIN
  SELECT organization_id INTO v_org_id 
  FROM public.users WHERE id = auth.uid();
  
  INSERT INTO public.audit_logs (
    organization_id,
    user_id,
    action,
    resource_type,
    resource_id,
    details
  ) VALUES (
    v_org_id,
    auth.uid(),
    p_action,
    p_resource_type,
    p_resource_id,
    p_details
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- FUNCTION: Auto-create organization for first user
-- =============================================
CREATE OR REPLACE FUNCTION public.create_default_organization()
RETURNS TRIGGER AS $$
DECLARE
  v_org_id UUID;
BEGIN
  -- Check if user already has an organization
  IF NEW.organization_id IS NULL THEN
    -- Create a new organization
    INSERT INTO public.organizations (name)
    VALUES (COALESCE(NEW.full_name || '''s Organization', 'My Organization'))
    RETURNING id INTO v_org_id;
    
    -- Update user with new organization
    UPDATE public.users
    SET organization_id = v_org_id,
        role = 'admin'
    WHERE id = NEW.id;
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to create organization for new users
DROP TRIGGER IF EXISTS on_user_created_create_org ON public.users;
CREATE TRIGGER on_user_created_create_org
  AFTER INSERT ON public.users
  FOR EACH ROW EXECUTE FUNCTION public.create_default_organization();

-- =============================================
-- FUNCTION: Check and create alerts based on sensor readings
-- =============================================
CREATE OR REPLACE FUNCTION public.check_sensor_thresholds()
RETURNS TRIGGER AS $$
DECLARE
  v_device RECORD;
  v_alert_message TEXT;
  v_severity TEXT;
BEGIN
  -- Get device info
  SELECT * INTO v_device FROM public.devices WHERE id = NEW.device_id;
  
  -- Check pH levels
  IF NEW.ph IS NOT NULL THEN
    IF NEW.ph < 6.5 OR NEW.ph > 8.5 THEN
      v_severity := CASE 
        WHEN NEW.ph < 6.0 OR NEW.ph > 9.0 THEN 'critical'
        WHEN NEW.ph < 6.5 OR NEW.ph > 8.5 THEN 'high'
        ELSE 'medium'
      END;
      
      v_alert_message := format('pH level %s is outside safe range (6.5-8.5) for device %s', 
                                NEW.ph, v_device.name);
      
      INSERT INTO public.alerts (device_id, type, severity, message)
      VALUES (NEW.device_id, 'pH_out_of_range', v_severity, v_alert_message);
    END IF;
  END IF;
  
  -- Check turbidity
  IF NEW.turbidity IS NOT NULL AND NEW.turbidity > 5 THEN
    v_severity := CASE 
      WHEN NEW.turbidity > 10 THEN 'critical'
      WHEN NEW.turbidity > 7 THEN 'high'
      ELSE 'medium'
    END;
    
    v_alert_message := format('High turbidity detected: %s NTU on device %s', 
                              NEW.turbidity, v_device.name);
    
    INSERT INTO public.alerts (device_id, type, severity, message)
    VALUES (NEW.device_id, 'high_turbidity', v_severity, v_alert_message);
  END IF;
  
  -- Check TDS
  IF NEW.tds IS NOT NULL AND NEW.tds > 500 THEN
    v_severity := CASE 
      WHEN NEW.tds > 1000 THEN 'critical'
      WHEN NEW.tds > 750 THEN 'high'
      ELSE 'medium'
    END;
    
    v_alert_message := format('High TDS detected: %s ppm on device %s', 
                              NEW.tds, v_device.name);
    
    INSERT INTO public.alerts (device_id, type, severity, message)
    VALUES (NEW.device_id, 'high_tds', v_severity, v_alert_message);
  END IF;
  
  -- Check contamination score
  IF NEW.contamination_score IS NOT NULL AND NEW.contamination_score > 70 THEN
    v_severity := CASE 
      WHEN NEW.contamination_score > 90 THEN 'critical'
      WHEN NEW.contamination_score > 80 THEN 'high'
      ELSE 'medium'
    END;
    
    v_alert_message := format('High contamination score: %s on device %s', 
                              NEW.contamination_score, v_device.name);
    
    INSERT INTO public.alerts (device_id, type, severity, message)
    VALUES (NEW.device_id, 'high_contamination', v_severity, v_alert_message);
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to check thresholds on new sensor readings
DROP TRIGGER IF EXISTS check_thresholds_on_reading ON public.sensor_readings;
CREATE TRIGGER check_thresholds_on_reading
  AFTER INSERT ON public.sensor_readings
  FOR EACH ROW EXECUTE FUNCTION public.check_sensor_thresholds();

-- =============================================
-- FUNCTION: Update device last_seen_at
-- =============================================
CREATE OR REPLACE FUNCTION public.update_device_last_seen()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.devices
  SET last_seen_at = NOW(),
      status = 'online'
  WHERE id = NEW.device_id;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger to update device status on new readings
DROP TRIGGER IF EXISTS update_last_seen_on_reading ON public.sensor_readings;
CREATE TRIGGER update_last_seen_on_reading
  AFTER INSERT ON public.sensor_readings
  FOR EACH ROW EXECUTE FUNCTION public.update_device_last_seen();

-- =============================================
-- FUNCTION: Generate API key
-- =============================================
CREATE OR REPLACE FUNCTION public.generate_api_key()
RETURNS TEXT AS $$
DECLARE
  v_key TEXT;
BEGIN
  v_key := 'hsk_' || encode(gen_random_bytes(32), 'hex');
  RETURN v_key;
END;
$$ LANGUAGE plpgsql;

-- =============================================
-- FUNCTION: Hash API key
-- =============================================
CREATE OR REPLACE FUNCTION public.hash_api_key(p_key TEXT)
RETURNS TEXT AS $$
BEGIN
  RETURN encode(digest(p_key, 'sha256'), 'hex');
END;
$$ LANGUAGE plpgsql;

-- =============================================
-- FUNCTION: Clean up old sensor readings
-- =============================================
CREATE OR REPLACE FUNCTION public.cleanup_old_sensor_readings()
RETURNS INTEGER AS $$
DECLARE
  v_deleted INTEGER;
BEGIN
  -- Delete readings older than 90 days
  DELETE FROM public.sensor_readings
  WHERE created_at < NOW() - INTERVAL '90 days';
  
  GET DIAGNOSTICS v_deleted = ROW_COUNT;
  RETURN v_deleted;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- =============================================
-- FUNCTION: Get device statistics
-- =============================================
CREATE OR REPLACE FUNCTION public.get_device_statistics(p_device_id UUID, p_hours INTEGER DEFAULT 24)
RETURNS TABLE (
  avg_ph DECIMAL,
  avg_turbidity DECIMAL,
  avg_tds DECIMAL,
  avg_temperature DECIMAL,
  avg_contamination_score DECIMAL,
  reading_count BIGINT
) AS $$
BEGIN
  RETURN QUERY
  SELECT 
    AVG(ph)::DECIMAL,
    AVG(turbidity)::DECIMAL,
    AVG(tds)::DECIMAL,
    AVG(temperature)::DECIMAL,
    AVG(contamination_score)::DECIMAL,
    COUNT(*)::BIGINT
  FROM public.sensor_readings
  WHERE device_id = p_device_id
    AND timestamp > NOW() - (p_hours || ' hours')::INTERVAL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
