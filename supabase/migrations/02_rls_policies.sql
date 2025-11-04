-- HydroScan Row Level Security Policies
-- Migration 02: RLS Policies

-- =============================================
-- HELPER FUNCTION: Get user's organization
-- =============================================
CREATE OR REPLACE FUNCTION public.get_user_organization_id()
RETURNS UUID AS $$
  SELECT organization_id FROM public.users WHERE id = auth.uid();
$$ LANGUAGE SQL SECURITY DEFINER;

-- =============================================
-- USERS POLICIES
-- =============================================
CREATE POLICY "Users can view own profile"
  ON public.users FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "Users can update own profile"
  ON public.users FOR UPDATE
  USING (auth.uid() = id);

CREATE POLICY "Users can view org members"
  ON public.users FOR SELECT
  USING (
    organization_id IN (
      SELECT organization_id FROM public.users WHERE id = auth.uid()
    )
  );

-- =============================================
-- ORGANIZATIONS POLICIES
-- =============================================
CREATE POLICY "Users can view own organization"
  ON public.organizations FOR SELECT
  USING (
    id IN (
      SELECT organization_id FROM public.users WHERE id = auth.uid()
    )
  );

CREATE POLICY "Admins can update organization"
  ON public.organizations FOR UPDATE
  USING (
    id IN (
      SELECT organization_id FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- ORGANIZATION INVITATIONS POLICIES
-- =============================================
CREATE POLICY "Users can view org invitations"
  ON public.organization_invitations FOR SELECT
  USING (
    organization_id IN (
      SELECT organization_id FROM public.users WHERE id = auth.uid()
    )
  );

CREATE POLICY "Admins can create invitations"
  ON public.organization_invitations FOR INSERT
  WITH CHECK (
    organization_id IN (
      SELECT organization_id FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

CREATE POLICY "Admins can delete invitations"
  ON public.organization_invitations FOR DELETE
  USING (
    organization_id IN (
      SELECT organization_id FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- DEVICES POLICIES
-- =============================================
CREATE POLICY "Users can view org devices"
  ON public.devices FOR SELECT
  USING (
    organization_id = public.get_user_organization_id()
  );

CREATE POLICY "Admins and technicians can create devices"
  ON public.devices FOR INSERT
  WITH CHECK (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role IN ('admin', 'technician')
    )
  );

CREATE POLICY "Admins and technicians can update devices"
  ON public.devices FOR UPDATE
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role IN ('admin', 'technician')
    )
  );

CREATE POLICY "Admins can delete devices"
  ON public.devices FOR DELETE
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- SENSOR READINGS POLICIES
-- =============================================
CREATE POLICY "Users can view org sensor readings"
  ON public.sensor_readings FOR SELECT
  USING (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "System can insert sensor readings"
  ON public.sensor_readings FOR INSERT
  WITH CHECK (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

-- =============================================
-- ALERTS POLICIES
-- =============================================
CREATE POLICY "Users can view org alerts"
  ON public.alerts FOR SELECT
  USING (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "System can create alerts"
  ON public.alerts FOR INSERT
  WITH CHECK (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "Users can update alerts"
  ON public.alerts FOR UPDATE
  USING (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

-- =============================================
-- ALERT RULES POLICIES
-- =============================================
CREATE POLICY "Users can view org alert rules"
  ON public.alert_rules FOR SELECT
  USING (organization_id = public.get_user_organization_id());

CREATE POLICY "Admins can manage alert rules"
  ON public.alert_rules FOR ALL
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- ALERT TEMPLATES POLICIES
-- =============================================
CREATE POLICY "Users can view alert templates"
  ON public.alert_templates FOR SELECT
  USING (
    organization_id = public.get_user_organization_id() OR
    is_global = TRUE
  );

CREATE POLICY "Admins can manage templates"
  ON public.alert_templates FOR ALL
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- CALIBRATION LOGS POLICIES
-- =============================================
CREATE POLICY "Users can view org calibration logs"
  ON public.calibration_logs FOR SELECT
  USING (
    sensor_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "Technicians can create calibration logs"
  ON public.calibration_logs FOR INSERT
  WITH CHECK (
    sensor_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    ) AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role IN ('admin', 'technician')
    )
  );

-- =============================================
-- MAINTENANCE LOGS POLICIES
-- =============================================
CREATE POLICY "Users can view org maintenance logs"
  ON public.maintenance_logs FOR SELECT
  USING (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "Technicians can create maintenance logs"
  ON public.maintenance_logs FOR INSERT
  WITH CHECK (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    ) AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role IN ('admin', 'technician')
    )
  );

-- =============================================
-- API KEYS POLICIES
-- =============================================
CREATE POLICY "Admins can view org API keys"
  ON public.api_keys FOR SELECT
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

CREATE POLICY "Admins can manage API keys"
  ON public.api_keys FOR ALL
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- AUDIT LOGS POLICIES
-- =============================================
CREATE POLICY "Admins can view org audit logs"
  ON public.audit_logs FOR SELECT
  USING (
    organization_id = public.get_user_organization_id() AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

CREATE POLICY "System can create audit logs"
  ON public.audit_logs FOR INSERT
  WITH CHECK (TRUE);

-- =============================================
-- FIRMWARE VERSIONS POLICIES
-- =============================================
CREATE POLICY "Users can view firmware versions"
  ON public.firmware_versions FOR SELECT
  USING (TRUE);

CREATE POLICY "Admins can manage firmware"
  ON public.firmware_versions FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role = 'admin'
    )
  );

-- =============================================
-- DEVICE COMMANDS POLICIES
-- =============================================
CREATE POLICY "Users can view org device commands"
  ON public.device_commands FOR SELECT
  USING (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    )
  );

CREATE POLICY "Technicians can create device commands"
  ON public.device_commands FOR INSERT
  WITH CHECK (
    device_id IN (
      SELECT id FROM public.devices 
      WHERE organization_id = public.get_user_organization_id()
    ) AND
    EXISTS (
      SELECT 1 FROM public.users 
      WHERE id = auth.uid() AND role IN ('admin', 'technician')
    )
  );
