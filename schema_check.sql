


SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


CREATE SCHEMA IF NOT EXISTS "public";


ALTER SCHEMA "public" OWNER TO "pg_database_owner";


COMMENT ON SCHEMA "public" IS 'standard public schema';



CREATE OR REPLACE FUNCTION "public"."cleanup_old_notifications"() RETURNS "void"
    LANGUAGE "plpgsql"
    AS $$
BEGIN
    DELETE FROM notifications 
    WHERE created_at < NOW() - INTERVAL '30 days' 
    AND is_read = true;
END;
$$;


ALTER FUNCTION "public"."cleanup_old_notifications"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."create_user_from_access_request"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    AS $$
BEGIN
    -- Only proceed if status changed to 'approved'
    IF NEW.status = 'approved' AND OLD.status != 'approved' THEN
        -- Create user account in auth.users (this would typically be done via Supabase Auth API)
        -- For now, we'll create a record in the users table
        INSERT INTO api.users (
            id,
            email,
            first_name,
            last_name,
            role,
            created_at
        ) VALUES (
            gen_random_uuid(),
            NEW.email,
            NEW.first_name,
            NEW.last_name,
            NEW.requested_role,
            NOW()
        )
        ON CONFLICT (email) DO NOTHING; -- Prevent duplicate users
        
        -- Create notification for the new user
        INSERT INTO notifications (
            id,
            user_id,
            title,
            message,
            type,
            related_id,
            is_read,
            created_at
        ) VALUES (
            gen_random_uuid(),
            (SELECT id FROM api.users WHERE email = NEW.email),
            'Access Approved',
            'Your access request has been approved. You can now log in to the application.',
            'access_response',
            NEW.id::text,
            false,
            NOW()
        );
    END IF;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."create_user_from_access_request"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."get_avatar_url"("user_id" "uuid") RETURNS "text"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
DECLARE
    avatar_path TEXT;
BEGIN
    -- Get the avatar_url from the user record
    SELECT avatar_url INTO avatar_path
    FROM api.users
    WHERE id = user_id;
    
    -- If avatar_url exists, return the full public URL
    IF avatar_path IS NOT NULL THEN
        RETURN 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/avatars/' || avatar_path;
    ELSE
        RETURN NULL;
    END IF;
END;
$$;


ALTER FUNCTION "public"."get_avatar_url"("user_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."notify_admins_new_access_request"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    AS $$
BEGIN
    -- Send notification to all admin users
    INSERT INTO notifications (
        id,
        user_id,
        title,
        message,
        type,
        related_id,
        is_read,
        created_at
    )
    SELECT 
        gen_random_uuid(),
        users.id,
        'New Access Request',
        'A new user has requested access: ' || NEW.first_name || ' ' || NEW.last_name || ' (' || NEW.email || ')',
        'access_request',
        NEW.id::text,
        false,
        NOW()
    FROM api.users 
    WHERE users.role = 'admin';
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."notify_admins_new_access_request"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_updated_at_column"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;


ALTER FUNCTION "public"."update_updated_at_column"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_user_avatar"("user_id" "uuid", "new_avatar_path" "text") RETURNS boolean
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
BEGIN
    -- Update the user's avatar_url
    UPDATE api.users
    SET avatar_url = new_avatar_path,
        updated_at = NOW()
    WHERE id = user_id;
    
    -- Return true if update was successful
    RETURN FOUND;
END;
$$;


ALTER FUNCTION "public"."update_user_avatar"("user_id" "uuid", "new_avatar_path" "text") OWNER TO "postgres";


CREATE OR REPLACE VIEW "public"."access_request_stats" AS
 SELECT "count"(*) FILTER (WHERE (("access_requests"."status")::"text" = 'pending'::"text")) AS "pending_requests",
    "count"(*) FILTER (WHERE (("access_requests"."status")::"text" = 'approved'::"text")) AS "approved_requests",
    "count"(*) FILTER (WHERE (("access_requests"."status")::"text" = 'denied'::"text")) AS "denied_requests",
    "count"(*) FILTER (WHERE ("access_requests"."created_at" >= (CURRENT_DATE - '7 days'::interval))) AS "requests_this_week",
    "count"(*) FILTER (WHERE ("access_requests"."created_at" >= (CURRENT_DATE - '30 days'::interval))) AS "requests_this_month"
   FROM "api"."access_requests";


ALTER TABLE "public"."access_request_stats" OWNER TO "postgres";

SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "public"."swap_requests" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "requester_id" "uuid" NOT NULL,
    "current_holder_id" "uuid" NOT NULL,
    "tool_ids" "uuid"[] NOT NULL,
    "status" "text" DEFAULT 'pending'::"text" NOT NULL,
    "message" "text",
    "created_at" timestamp with time zone DEFAULT "now"(),
    "responded_at" timestamp with time zone,
    "response_message" "text",
    CONSTRAINT "swap_requests_status_check" CHECK (("status" = ANY (ARRAY['pending'::"text", 'approved'::"text", 'denied'::"text", 'cancelled'::"text"])))
);


ALTER TABLE "public"."swap_requests" OWNER TO "postgres";


COMMENT ON TABLE "public"."swap_requests" IS 'Tool swap requests between users';



COMMENT ON COLUMN "public"."swap_requests"."tool_ids" IS 'Array of tool UUIDs being requested';



ALTER TABLE ONLY "public"."swap_requests"
    ADD CONSTRAINT "swap_requests_pkey" PRIMARY KEY ("id");



CREATE INDEX "idx_swap_requests_holder" ON "public"."swap_requests" USING "btree" ("current_holder_id");



CREATE INDEX "idx_swap_requests_requester" ON "public"."swap_requests" USING "btree" ("requester_id");



CREATE INDEX "idx_swap_requests_status" ON "public"."swap_requests" USING "btree" ("status");



ALTER TABLE ONLY "public"."swap_requests"
    ADD CONSTRAINT "swap_requests_current_holder_id_fkey" FOREIGN KEY ("current_holder_id") REFERENCES "api"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."swap_requests"
    ADD CONSTRAINT "swap_requests_requester_id_fkey" FOREIGN KEY ("requester_id") REFERENCES "api"."users"("id") ON DELETE CASCADE;



CREATE POLICY "Current holders can update swap requests" ON "public"."swap_requests" FOR UPDATE USING (("auth"."uid"() = "current_holder_id"));



CREATE POLICY "Users can create swap requests" ON "public"."swap_requests" FOR INSERT WITH CHECK (("auth"."uid"() = "requester_id"));



CREATE POLICY "Users can view swap requests they're involved in" ON "public"."swap_requests" FOR SELECT USING ((("auth"."uid"() = "requester_id") OR ("auth"."uid"() = "current_holder_id")));



ALTER TABLE "public"."swap_requests" ENABLE ROW LEVEL SECURITY;


GRANT USAGE ON SCHEMA "public" TO "postgres";
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";



GRANT ALL ON FUNCTION "public"."cleanup_old_notifications"() TO "anon";
GRANT ALL ON FUNCTION "public"."cleanup_old_notifications"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."cleanup_old_notifications"() TO "service_role";



GRANT ALL ON FUNCTION "public"."create_user_from_access_request"() TO "anon";
GRANT ALL ON FUNCTION "public"."create_user_from_access_request"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."create_user_from_access_request"() TO "service_role";



GRANT ALL ON FUNCTION "public"."get_avatar_url"("user_id" "uuid") TO "anon";
GRANT ALL ON FUNCTION "public"."get_avatar_url"("user_id" "uuid") TO "authenticated";
GRANT ALL ON FUNCTION "public"."get_avatar_url"("user_id" "uuid") TO "service_role";



GRANT ALL ON FUNCTION "public"."notify_admins_new_access_request"() TO "anon";
GRANT ALL ON FUNCTION "public"."notify_admins_new_access_request"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."notify_admins_new_access_request"() TO "service_role";



GRANT ALL ON FUNCTION "public"."update_updated_at_column"() TO "anon";
GRANT ALL ON FUNCTION "public"."update_updated_at_column"() TO "authenticated";
GRANT ALL ON FUNCTION "public"."update_updated_at_column"() TO "service_role";



GRANT ALL ON FUNCTION "public"."update_user_avatar"("user_id" "uuid", "new_avatar_path" "text") TO "anon";
GRANT ALL ON FUNCTION "public"."update_user_avatar"("user_id" "uuid", "new_avatar_path" "text") TO "authenticated";
GRANT ALL ON FUNCTION "public"."update_user_avatar"("user_id" "uuid", "new_avatar_path" "text") TO "service_role";



GRANT ALL ON TABLE "public"."access_request_stats" TO "anon";
GRANT ALL ON TABLE "public"."access_request_stats" TO "authenticated";
GRANT ALL ON TABLE "public"."access_request_stats" TO "service_role";



GRANT ALL ON TABLE "public"."swap_requests" TO "anon";
GRANT ALL ON TABLE "public"."swap_requests" TO "authenticated";
GRANT ALL ON TABLE "public"."swap_requests" TO "service_role";



ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES  TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES  TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES  TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON SEQUENCES  TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS  TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS  TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS  TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON FUNCTIONS  TO "service_role";






ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES  TO "postgres";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES  TO "anon";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES  TO "authenticated";
ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES  TO "service_role";






RESET ALL;
