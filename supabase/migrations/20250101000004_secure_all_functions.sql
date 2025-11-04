-- #### METADATA ####
--
-- >-  **Title:** Secure All Database Functions
-- >-  **Description:** This migration updates all custom PostgreSQL functions to include `SET search_path = ''`. This is a critical security enhancement that prevents potential function hijacking by explicitly defining the schema search path, mitigating the "Function Search Path Mutable" warning from Supabase.
-- >-  **Author:** Dualite Alpha
-- >-  **Created At:** 2025-01-01 00:00:04
--
-- #### MIGRATION SCRIPT ####

/*
  # [Function] handle_new_user
  [This trigger function automatically creates a profile for a new user in the public.users table after they sign up and confirm their email. It also creates a new organization for them and assigns them as the 'admin'.]

  ## Query Description: [This operation modifies the handle_new_user function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.handle_new_user()
  
  ## Security Implications:
  - RLS Status: [N/A]
  - Policy Changes: [No]
  - Auth Requirements: [Triggered by auth service]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [No change to trigger itself]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  new_org_id UUID;
  user_full_name TEXT;
BEGIN
  -- Create a new organization for the user
  INSERT INTO public.organizations (name)
  VALUES (new.raw_user_meta_data->>'full_name' || '''s Organization')
  RETURNING id INTO new_org_id;

  -- Extract full_name, fallback to a generated name
  user_full_name := COALESCE(
    new.raw_user_meta_data->>'full_name',
    'User ' || substr(new.id::text, 1, 8)
  );

  -- Insert a new row into the public.users table
  INSERT INTO public.users (id, email, full_name, role, organization_id, status)
  VALUES (
    new.id,
    new.email,
    user_full_name,
    'admin', -- First user is admin of their own org
    new_org_id,
    'active'
  );
  RETURN new;
END;
$$;

/*
  # [Function] get_user_role
  [This function retrieves the role of a user from the public.users table based on their UUID.]

  ## Query Description: [This operation modifies the get_user_role function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.get_user_role(user_id uuid)
  
  ## Security Implications:
  - RLS Status: [N/A]
  - Policy Changes: [No]
  - Auth Requirements: [Used in RLS policies]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [N/A]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.get_user_role(user_id uuid)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
STABLE
SET search_path = ''
AS $$
DECLARE
  user_role TEXT;
BEGIN
  SELECT role INTO user_role
  FROM public.users
  WHERE id = user_id;
  RETURN user_role;
END;
$$;

/*
  # [Function] get_user_organization_id
  [This function retrieves the organization ID of a user from the public.users table based on their UUID.]

  ## Query Description: [This operation modifies the get_user_organization_id function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.get_user_organization_id(user_id uuid)
  
  ## Security Implications:
  - RLS Status: [N/A]
  - Policy Changes: [No]
  - Auth Requirements: [Used in RLS policies]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [N/A]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.get_user_organization_id(user_id uuid)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
STABLE
SET search_path = ''
AS $$
DECLARE
  org_id UUID;
BEGIN
  SELECT organization_id INTO org_id
  FROM public.users
  WHERE id = user_id;
  RETURN org_id;
END;
$$;

/*
  # [Function] can_user_perform_action
  [This function checks if a user has the required role to perform an action. It's a helper for RLS policies.]

  ## Query Description: [This operation modifies the can_user_perform_action function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.can_user_perform_action(user_id uuid, required_role text)
  
  ## Security Implications:
  - RLS Status: [N/A]
  - Policy Changes: [No]
  - Auth Requirements: [Used in RLS policies]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [N/A]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.can_user_perform_action(user_id uuid, required_role text)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
STABLE
SET search_path = ''
AS $$
DECLARE
  user_role TEXT;
BEGIN
  SELECT role INTO user_role FROM public.users WHERE id = user_id;
  IF user_role = 'admin' THEN
    RETURN TRUE;
  ELSIF user_role = 'technician' AND required_role IN ('technician', 'viewer') THEN
    RETURN TRUE;
  ELSIF user_role = 'viewer' AND required_role = 'viewer' THEN
    RETURN TRUE;
  ELSE
    RETURN FALSE;
  END IF;
END;
$$;

/*
  # [Function] get_device_health
  [This function calculates a health status for a device based on its last seen time, battery level, and signal strength.]

  ## Query Description: [This operation modifies the get_device_health function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.get_device_health(device_id_param uuid)
  
  ## Security Implications:
  - RLS Status: [N/A]
  - Policy Changes: [No]
  - Auth Requirements: [N/A]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [N/A]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.get_device_health(device_id_param uuid)
RETURNS public.device_health_status
LANGUAGE plpgsql
STABLE
SET search_path = ''
AS $$
DECLARE
    last_seen_time TIMESTAMP WITH TIME ZONE;
    battery_level_val INT;
    wifi_signal_strength_val INT;
    health_status public.device_health_status;
BEGIN
    SELECT last_seen, battery_level, wifi_signal_strength
    INTO last_seen_time, battery_level_val, wifi_signal_strength_val
    FROM public.devices
    WHERE id = device_id_param;

    IF last_seen_time IS NULL OR last_seen_time < NOW() - INTERVAL '1 hour' THEN
        health_status := 'offline';
    ELSIF battery_level_val < 20 OR wifi_signal_strength_val < -80 THEN
        health_status := 'warning';
    ELSE
        health_status := 'healthy';
    END IF;

    RETURN health_status;
END;
$$;

/*
  # [Function] analyze_contamination
  [This function calculates a contamination score based on sensor readings. It's a mock AI analysis function.]

  ## Query Description: [This operation modifies the analyze_contamination function to enhance security by setting a fixed search_path. This prevents potential hijacking of the function by malicious actors who might create objects with the same names in other schemas. It's a non-destructive security improvement.]
  
  ## Metadata:
  - Schema-Category: ["Structural"]
  - Impact-Level: ["Low"]
  - Requires-Backup: [false]
  - Reversible: [true]
  
  ## Structure Details:
  - Function: public.analyze_contamination(ph_val double precision, turbidity_val double precision, tds_val integer, temp_val double precision)
  
  ## Security Implications:
  - RLS Status: [N/A]
  - PolicyChanges: [No]
  - Auth Requirements: [N/A]
  
  ## Performance Impact:
  - Indexes: [N/A]
  - Triggers: [N/A]
  - Estimated Impact: [Negligible performance impact.]
*/
CREATE OR REPLACE FUNCTION public.analyze_contamination(
    ph_val double precision,
    turbidity_val double precision,
    tds_val integer,
    temp_val double precision
)
RETURNS double precision
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
DECLARE
    score double precision := 0.0;
    ph_score double precision := 0.0;
    turbidity_score double precision := 0.0;
    tds_score double precision := 0.0;
BEGIN
    -- pH score (ideal is 7.0)
    ph_score := 10 * (ABS(ph_val - 7.0));

    -- Turbidity score (ideal is < 1.0)
    IF turbidity_val > 5.0 THEN
        turbidity_score := 40 + (turbidity_val - 5.0) * 2;
    ELSIF turbidity_val > 1.0 THEN
        turbidity_score := (turbidity_val - 1.0) * 10;
    END IF;

    -- TDS score (ideal is < 300)
    IF tds_val > 500 THEN
        tds_score := 30 + (tds_val - 500) * 0.05;
    ELSIF tds_val > 300 THEN
        tds_score := (tds_val - 300) * 0.1;
    END IF;

    -- Combine scores with weighting
    score := (ph_score * 0.3) + (turbidity_score * 0.4) + (tds_score * 0.3);

    -- Clamp score between 0 and 100
    score := GREATEST(0.0, LEAST(100.0, score));

    RETURN score;
END;
$$;
