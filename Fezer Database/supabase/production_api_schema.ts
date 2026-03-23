/**
 * Production PostgREST API schema (TypeScript types).
 *
 * Source: Remote production Supabase project (project-id: bpnwodgubpmhhkpoygip).
 * Schemas included: public, api, user_management, team_management.
 *
 * Regenerate with:
 *   cd "Fezer Database" && supabase gen types typescript --project-id bpnwodgubpmhhkpoygip --schema public --schema api --schema user_management --schema team_management > supabase/production_api_schema.ts
 *
 * Requires: supabase CLI logged in (supabase login) or SUPABASE_ACCESS_TOKEN set.
 */

export type Json =
  | string
  | number
  | boolean
  | null
  | { [key: string]: Json | undefined }
  | Json[]

export type Database = {
  // Allows to automatically instantiate createClient with right options
  // instead of createClient<Database, { PostgrestVersion: 'XX' }>(URL, KEY)
  __InternalSupabase: {
    PostgrestVersion: "12.2.3 (519615d)"
  }
  api: {
    Tables: {
      attendance: {
        Row: {
          clock_in: string | null
          clock_out: string | null
          clock_out_photo_url: string | null
          created_at: string | null
          id: string
          is_equipped: boolean | null
          location: string | null
          notes: string | null
          photo_url: string | null
          project_id: string | null
          user_id: string
          work_photos: string[] | null
        }
        Insert: {
          clock_in?: string | null
          clock_out?: string | null
          clock_out_photo_url?: string | null
          created_at?: string | null
          id?: string
          is_equipped?: boolean | null
          location?: string | null
          notes?: string | null
          photo_url?: string | null
          project_id?: string | null
          user_id: string
          work_photos?: string[] | null
        }
        Update: {
          clock_in?: string | null
          clock_out?: string | null
          clock_out_photo_url?: string | null
          created_at?: string | null
          id?: string
          is_equipped?: boolean | null
          location?: string | null
          notes?: string | null
          photo_url?: string | null
          project_id?: string | null
          user_id?: string
          work_photos?: string[] | null
        }
        Relationships: [
          {
            foreignKeyName: "attendance_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      chat_messages: {
        Row: {
          chat_id: string
          content: string
          created_at: string
          id: string
          metadata: Json
          sender_id: string | null
          sender_type: string
        }
        Insert: {
          chat_id: string
          content: string
          created_at?: string
          id?: string
          metadata?: Json
          sender_id?: string | null
          sender_type: string
        }
        Update: {
          chat_id?: string
          content?: string
          created_at?: string
          id?: string
          metadata?: Json
          sender_id?: string | null
          sender_type?: string
        }
        Relationships: [
          {
            foreignKeyName: "chat_messages_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "chats"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_messages_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "chats_with_last_message"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_messages_sender_id_fkey"
            columns: ["sender_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      chat_participants: {
        Row: {
          chat_id: string
          id: string
          joined_at: string
          role: string
          user_id: string
        }
        Insert: {
          chat_id: string
          id?: string
          joined_at?: string
          role?: string
          user_id: string
        }
        Update: {
          chat_id?: string
          id?: string
          joined_at?: string
          role?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "chat_participants_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "chats"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_participants_chat_id_fkey"
            columns: ["chat_id"]
            isOneToOne: false
            referencedRelation: "chats_with_last_message"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "chat_participants_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      chats: {
        Row: {
          created_at: string
          created_by: string | null
          id: string
          is_archived: boolean
          title: string | null
          updated_at: string
        }
        Insert: {
          created_at?: string
          created_by?: string | null
          id?: string
          is_archived?: boolean
          title?: string | null
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string | null
          id?: string
          is_archived?: boolean
          title?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "chats_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      companies: {
        Row: {
          created_at: string
          created_by: string
          id: string
          image_url: string | null
          is_active: boolean
          name: string
          slug: string | null
          updated_at: string
        }
        Insert: {
          created_at?: string
          created_by: string
          id?: string
          image_url?: string | null
          is_active?: boolean
          name: string
          slug?: string | null
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string
          id?: string
          image_url?: string | null
          is_active?: boolean
          name?: string
          slug?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "companies_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      company_invitations: {
        Row: {
          accepted_at: string | null
          accepted_by: string | null
          company_id: string
          created_at: string
          email: string | null
          expires_at: string
          id: string
          invite_type: string
          invited_by: string
          max_uses: number | null
          role: string
          status: string
          team_id: string | null
          token: string
          use_count: number
        }
        Insert: {
          accepted_at?: string | null
          accepted_by?: string | null
          company_id: string
          created_at?: string
          email?: string | null
          expires_at?: string
          id?: string
          invite_type: string
          invited_by: string
          max_uses?: number | null
          role?: string
          status?: string
          team_id?: string | null
          token?: string
          use_count?: number
        }
        Update: {
          accepted_at?: string | null
          accepted_by?: string | null
          company_id?: string
          created_at?: string
          email?: string | null
          expires_at?: string
          id?: string
          invite_type?: string
          invited_by?: string
          max_uses?: number | null
          role?: string
          status?: string
          team_id?: string | null
          token?: string
          use_count?: number
        }
        Relationships: [
          {
            foreignKeyName: "company_invitations_accepted_by_fkey"
            columns: ["accepted_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_invitations_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_invitations_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_invitations_invited_by_fkey"
            columns: ["invited_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_invitations_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_invitations_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams_with_counts"
            referencedColumns: ["id"]
          },
        ]
      }
      company_join_requests: {
        Row: {
          assigned_role: string
          assigned_team_id: string | null
          company_id: string
          created_at: string
          id: string
          message: string | null
          reviewed_at: string | null
          reviewed_by: string | null
          source: string
          source_tool_id: string | null
          status: string
          user_id: string
        }
        Insert: {
          assigned_role?: string
          assigned_team_id?: string | null
          company_id: string
          created_at?: string
          id?: string
          message?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          source?: string
          source_tool_id?: string | null
          status?: string
          user_id: string
        }
        Update: {
          assigned_role?: string
          assigned_team_id?: string | null
          company_id?: string
          created_at?: string
          id?: string
          message?: string | null
          reviewed_at?: string | null
          reviewed_by?: string | null
          source?: string
          source_tool_id?: string | null
          status?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "company_join_requests_assigned_team_id_fkey"
            columns: ["assigned_team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_assigned_team_id_fkey"
            columns: ["assigned_team_id"]
            isOneToOne: false
            referencedRelation: "teams_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_reviewed_by_fkey"
            columns: ["reviewed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_source_tool_id_fkey"
            columns: ["source_tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_join_requests_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      company_members: {
        Row: {
          company_id: string
          id: string
          joined_at: string
          role: string
          user_id: string
        }
        Insert: {
          company_id: string
          id?: string
          joined_at?: string
          role?: string
          user_id: string
        }
        Update: {
          company_id?: string
          id?: string
          joined_at?: string
          role?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "company_members_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_members_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "company_members_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      drawing_annotations: {
        Row: {
          annotation_data: Json
          created_at: string | null
          created_by: string
          drawing_id: string
          id: string
          updated_at: string | null
        }
        Insert: {
          annotation_data: Json
          created_at?: string | null
          created_by: string
          drawing_id: string
          id?: string
          updated_at?: string | null
        }
        Update: {
          annotation_data?: Json
          created_at?: string | null
          created_by?: string
          drawing_id?: string
          id?: string
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "drawing_annotations_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "drawing_annotations_drawing_id_fkey"
            columns: ["drawing_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
        ]
      }
      notifications: {
        Row: {
          created_at: string | null
          id: string
          is_read: boolean | null
          message: string
          related_id: string | null
          title: string
          type: string
          user_id: string
        }
        Insert: {
          created_at?: string | null
          id?: string
          is_read?: boolean | null
          message: string
          related_id?: string | null
          title: string
          type: string
          user_id: string
        }
        Update: {
          created_at?: string | null
          id?: string
          is_read?: boolean | null
          message?: string
          related_id?: string | null
          title?: string
          type?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "notifications_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      pins: {
        Row: {
          color: string | null
          created_by: string
          icon: string | null
          id: string
          latitude: number
          location: string | null
          longitude: number
          pin_type: string
          time_created: string
        }
        Insert: {
          color?: string | null
          created_by: string
          icon?: string | null
          id?: string
          latitude: number
          location?: string | null
          longitude: number
          pin_type: string
          time_created?: string
        }
        Update: {
          color?: string | null
          created_by?: string
          icon?: string | null
          id?: string
          latitude?: number
          location?: string | null
          longitude?: number
          pin_type?: string
          time_created?: string
        }
        Relationships: [
          {
            foreignKeyName: "pins_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      points_events: {
        Row: {
          event_type: string
          id: string
          metadata: Json
          occurred_at: string
          points: number
          user_id: string
        }
        Insert: {
          event_type: string
          id?: string
          metadata?: Json
          occurred_at?: string
          points: number
          user_id: string
        }
        Update: {
          event_type?: string
          id?: string
          metadata?: Json
          occurred_at?: string
          points?: number
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "points_events_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      project_drawings: {
        Row: {
          created_at: string | null
          created_by: string | null
          description: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id: string
          is_active: boolean | null
          name: string
          phase_id: string | null
          project_id: string
          updated_at: string | null
          uploaded_by: string | null
        }
        Insert: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id?: string
          is_active?: boolean | null
          name: string
          phase_id?: string | null
          project_id: string
          updated_at?: string | null
          uploaded_by?: string | null
        }
        Update: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          file_name?: string
          file_path?: string
          file_size?: number
          file_type?: string
          id?: string
          is_active?: boolean | null
          name?: string
          phase_id?: string | null
          project_id?: string
          updated_at?: string | null
          uploaded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_drawings_phase_id_fkey"
            columns: ["phase_id"]
            isOneToOne: false
            referencedRelation: "project_phases"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "project_drawings_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "project_drawings_uploaded_by_fkey"
            columns: ["uploaded_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      project_phases: {
        Row: {
          created_at: string | null
          created_by: string | null
          description: string | null
          end_date: string | null
          id: string
          name: string
          project_id: string
          start_date: string | null
          updated_at: string | null
        }
        Insert: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          end_date?: string | null
          id?: string
          name: string
          project_id: string
          start_date?: string | null
          updated_at?: string | null
        }
        Update: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          end_date?: string | null
          id?: string
          name?: string
          project_id?: string
          start_date?: string | null
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "project_phases_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      project_task_photos: {
        Row: {
          created_at: string | null
          description: string | null
          id: string
          photo_url: string
          project_id: string
          title: string
          updated_at: string | null
          uploaded_by: string
        }
        Insert: {
          created_at?: string | null
          description?: string | null
          id?: string
          photo_url: string
          project_id: string
          title: string
          updated_at?: string | null
          uploaded_by: string
        }
        Update: {
          created_at?: string | null
          description?: string | null
          id?: string
          photo_url?: string
          project_id?: string
          title?: string
          updated_at?: string | null
          uploaded_by?: string
        }
        Relationships: [
          {
            foreignKeyName: "project_task_photos_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "project_task_photos_uploaded_by_fkey"
            columns: ["uploaded_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      projects: {
        Row: {
          assigned_manager_id: string | null
          client_id: string | null
          created_at: string | null
          created_by: string
          description: string | null
          id: string
          is_active: boolean | null
          location: string | null
          name: string
        }
        Insert: {
          assigned_manager_id?: string | null
          client_id?: string | null
          created_at?: string | null
          created_by: string
          description?: string | null
          id?: string
          is_active?: boolean | null
          location?: string | null
          name: string
        }
        Update: {
          assigned_manager_id?: string | null
          client_id?: string | null
          created_at?: string | null
          created_by?: string
          description?: string | null
          id?: string
          is_active?: boolean | null
          location?: string | null
          name?: string
        }
        Relationships: [
          {
            foreignKeyName: "projects_assigned_manager_id_fkey"
            columns: ["assigned_manager_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "projects_client_id_fkey"
            columns: ["client_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      supplies: {
        Row: {
          assigned_to: string | null
          category: string | null
          company_id: string | null
          created_at: string
          created_by: string | null
          id: string
          image_url: string | null
          max_quantity: number | null
          name: string
          project_id: string | null
          purchase_price: number | null
          qr_code: string | null
          quantity: number
          serial_number: string | null
          status: string
          unit: string | null
        }
        Insert: {
          assigned_to?: string | null
          category?: string | null
          company_id?: string | null
          created_at?: string
          created_by?: string | null
          id?: string
          image_url?: string | null
          max_quantity?: number | null
          name: string
          project_id?: string | null
          purchase_price?: number | null
          qr_code?: string | null
          quantity?: number
          serial_number?: string | null
          status?: string
          unit?: string | null
        }
        Update: {
          assigned_to?: string | null
          category?: string | null
          company_id?: string | null
          created_at?: string
          created_by?: string | null
          id?: string
          image_url?: string | null
          max_quantity?: number | null
          name?: string
          project_id?: string | null
          purchase_price?: number | null
          qr_code?: string | null
          quantity?: number
          serial_number?: string | null
          status?: string
          unit?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "supplies_assigned_to_fkey"
            columns: ["assigned_to"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supplies_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supplies_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supplies_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supplies_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      supply_logs: {
        Row: {
          action: string
          id: string
          notes: string | null
          project_id: string | null
          quantity_delta: number | null
          supply_id: string
          timestamp: string
          user_id: string
        }
        Insert: {
          action: string
          id?: string
          notes?: string | null
          project_id?: string | null
          quantity_delta?: number | null
          supply_id: string
          timestamp?: string
          user_id: string
        }
        Update: {
          action?: string
          id?: string
          notes?: string | null
          project_id?: string | null
          quantity_delta?: number | null
          supply_id?: string
          timestamp?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "supply_logs_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supply_logs_supply_id_fkey"
            columns: ["supply_id"]
            isOneToOne: false
            referencedRelation: "supplies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "supply_logs_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      swap_requests: {
        Row: {
          created_at: string
          current_holder_id: string
          id: string
          message: string | null
          requester_id: string
          responded_at: string | null
          response_message: string | null
          status: string
          tenant_id: string | null
          tool_ids: string[]
        }
        Insert: {
          created_at?: string
          current_holder_id: string
          id?: string
          message?: string | null
          requester_id: string
          responded_at?: string | null
          response_message?: string | null
          status?: string
          tenant_id?: string | null
          tool_ids?: string[]
        }
        Update: {
          created_at?: string
          current_holder_id?: string
          id?: string
          message?: string | null
          requester_id?: string
          responded_at?: string | null
          response_message?: string | null
          status?: string
          tenant_id?: string | null
          tool_ids?: string[]
        }
        Relationships: []
      }
      task_attachments: {
        Row: {
          created_at: string | null
          created_by: string | null
          description: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id: string
          task_id: string
          uploaded_by: string | null
        }
        Insert: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id?: string
          task_id: string
          uploaded_by?: string | null
        }
        Update: {
          created_at?: string | null
          created_by?: string | null
          description?: string | null
          file_name?: string
          file_path?: string
          file_size?: number
          file_type?: string
          id?: string
          task_id?: string
          uploaded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "task_attachments_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "shared_tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_attachments_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_attachments_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_attachments_uploaded_by_fkey"
            columns: ["uploaded_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      task_categories: {
        Row: {
          color: string | null
          created_at: string | null
          description: string | null
          icon: string | null
          id: string
          is_active: boolean | null
          name: string
          updated_at: string | null
        }
        Insert: {
          color?: string | null
          created_at?: string | null
          description?: string | null
          icon?: string | null
          id?: string
          is_active?: boolean | null
          name: string
          updated_at?: string | null
        }
        Update: {
          color?: string | null
          created_at?: string | null
          description?: string | null
          icon?: string | null
          id?: string
          is_active?: boolean | null
          name?: string
          updated_at?: string | null
        }
        Relationships: []
      }
      task_checklist_items: {
        Row: {
          completed_at: string | null
          completed_by: string | null
          created_at: string
          details: string | null
          due_at: string | null
          id: string
          is_completed: boolean
          item_text: string | null
          owner_id: string
          sort_order: number | null
          status: string
          task_id: string | null
          title: string | null
          updated_at: string
        }
        Insert: {
          completed_at?: string | null
          completed_by?: string | null
          created_at?: string
          details?: string | null
          due_at?: string | null
          id?: string
          is_completed: boolean
          item_text?: string | null
          owner_id?: string
          sort_order?: number | null
          status?: string
          task_id?: string | null
          title?: string | null
          updated_at?: string
        }
        Update: {
          completed_at?: string | null
          completed_by?: string | null
          created_at?: string
          details?: string | null
          due_at?: string | null
          id?: string
          is_completed?: boolean
          item_text?: string | null
          owner_id?: string
          sort_order?: number | null
          status?: string
          task_id?: string | null
          title?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "task_checklist_items_completed_by_fkey"
            columns: ["completed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      task_collaborators: {
        Row: {
          can_complete: boolean
          can_edit: boolean
          can_leave: boolean
          created_at: string
          id: string
          task_id: string
          user_id: string
        }
        Insert: {
          can_complete?: boolean
          can_edit?: boolean
          can_leave?: boolean
          created_at?: string
          id?: string
          task_id: string
          user_id: string
        }
        Update: {
          can_complete?: boolean
          can_edit?: boolean
          can_leave?: boolean
          created_at?: string
          id?: string
          task_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "task_collaborators_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "shared_tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_collaborators_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_collaborators_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_collaborators_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      task_drawings: {
        Row: {
          created_at: string | null
          description: string | null
          drawing_type: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id: string
          task_id: string
          title: string
          updated_at: string | null
          uploaded_by: string | null
        }
        Insert: {
          created_at?: string | null
          description?: string | null
          drawing_type?: string | null
          file_name: string
          file_path: string
          file_size: number
          file_type: string
          id?: string
          task_id: string
          title: string
          updated_at?: string | null
          uploaded_by?: string | null
        }
        Update: {
          created_at?: string | null
          description?: string | null
          drawing_type?: string | null
          file_name?: string
          file_path?: string
          file_size?: number
          file_type?: string
          id?: string
          task_id?: string
          title?: string
          updated_at?: string | null
          uploaded_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "task_drawings_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "shared_tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_drawings_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_drawings_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_drawings_uploaded_by_fkey"
            columns: ["uploaded_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      task_share_invites: {
        Row: {
          created_at: string
          expires_at: string | null
          id: string
          invitee_email: string | null
          invitee_user_id: string | null
          inviter_id: string
          status: string
          task_id: string
          token: string
        }
        Insert: {
          created_at?: string
          expires_at?: string | null
          id?: string
          invitee_email?: string | null
          invitee_user_id?: string | null
          inviter_id: string
          status: string
          task_id: string
          token: string
        }
        Update: {
          created_at?: string
          expires_at?: string | null
          id?: string
          invitee_email?: string | null
          invitee_user_id?: string | null
          inviter_id?: string
          status?: string
          task_id?: string
          token?: string
        }
        Relationships: [
          {
            foreignKeyName: "task_share_invites_invitee_user_id_fkey"
            columns: ["invitee_user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_share_invites_inviter_id_fkey"
            columns: ["inviter_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_share_invites_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "shared_tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_share_invites_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_share_invites_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks_detailed"
            referencedColumns: ["id"]
          },
        ]
      }
      task_templates: {
        Row: {
          category_id: string | null
          created_at: string | null
          created_by: string | null
          default_priority: string | null
          description: string | null
          estimated_hours: number | null
          id: string
          instructions: string | null
          is_active: boolean | null
          location: string | null
          materials_needed: string | null
          name: string
          safety_requirements: string | null
          updated_at: string | null
        }
        Insert: {
          category_id?: string | null
          created_at?: string | null
          created_by?: string | null
          default_priority?: string | null
          description?: string | null
          estimated_hours?: number | null
          id?: string
          instructions?: string | null
          is_active?: boolean | null
          location?: string | null
          materials_needed?: string | null
          name: string
          safety_requirements?: string | null
          updated_at?: string | null
        }
        Update: {
          category_id?: string | null
          created_at?: string | null
          created_by?: string | null
          default_priority?: string | null
          description?: string | null
          estimated_hours?: number | null
          id?: string
          instructions?: string | null
          is_active?: boolean | null
          location?: string | null
          materials_needed?: string | null
          name?: string
          safety_requirements?: string | null
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "task_templates_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "task_categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_templates_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      task_updates: {
        Row: {
          content: string | null
          created_at: string | null
          hours_logged: number | null
          id: string
          new_value: string | null
          old_value: string | null
          photo_url: string | null
          task_id: string
          update_type: string
          updated_by: string | null
        }
        Insert: {
          content?: string | null
          created_at?: string | null
          hours_logged?: number | null
          id?: string
          new_value?: string | null
          old_value?: string | null
          photo_url?: string | null
          task_id: string
          update_type: string
          updated_by?: string | null
        }
        Update: {
          content?: string | null
          created_at?: string | null
          hours_logged?: number | null
          id?: string
          new_value?: string | null
          old_value?: string | null
          photo_url?: string | null
          task_id?: string
          update_type?: string
          updated_by?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "task_updates_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "shared_tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_updates_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_updates_task_id_fkey"
            columns: ["task_id"]
            isOneToOne: false
            referencedRelation: "tasks_detailed"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_updates_updated_by_fkey"
            columns: ["updated_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      tasks: {
        Row: {
          actual_hours: number | null
          annotation_x: number | null
          annotation_y: number | null
          assigned_to: string | null
          category_id: string | null
          completed_at: string | null
          created_at: string | null
          created_by: string | null
          dependencies: string | null
          description: string | null
          due_date: string | null
          estimated_hours: number | null
          id: string
          instructions: string | null
          is_active: boolean | null
          layer_id: string | null
          location: string | null
          materials_needed: string | null
          priority: string | null
          progress: number | null
          project_id: string | null
          safety_requirements: string | null
          status: string | null
          task_photo_id: string | null
          template_id: string | null
          title: string
          updated_at: string | null
        }
        Insert: {
          actual_hours?: number | null
          annotation_x?: number | null
          annotation_y?: number | null
          assigned_to?: string | null
          category_id?: string | null
          completed_at?: string | null
          created_at?: string | null
          created_by?: string | null
          dependencies?: string | null
          description?: string | null
          due_date?: string | null
          estimated_hours?: number | null
          id?: string
          instructions?: string | null
          is_active?: boolean | null
          layer_id?: string | null
          location?: string | null
          materials_needed?: string | null
          priority?: string | null
          progress?: number | null
          project_id?: string | null
          safety_requirements?: string | null
          status?: string | null
          task_photo_id?: string | null
          template_id?: string | null
          title: string
          updated_at?: string | null
        }
        Update: {
          actual_hours?: number | null
          annotation_x?: number | null
          annotation_y?: number | null
          assigned_to?: string | null
          category_id?: string | null
          completed_at?: string | null
          created_at?: string | null
          created_by?: string | null
          dependencies?: string | null
          description?: string | null
          due_date?: string | null
          estimated_hours?: number | null
          id?: string
          instructions?: string | null
          is_active?: boolean | null
          layer_id?: string | null
          location?: string | null
          materials_needed?: string | null
          priority?: string | null
          progress?: number | null
          project_id?: string | null
          safety_requirements?: string | null
          status?: string | null
          task_photo_id?: string | null
          template_id?: string | null
          title?: string
          updated_at?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_tasks_template_id"
            columns: ["template_id"]
            isOneToOne: false
            referencedRelation: "task_templates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_assigned_to_fkey"
            columns: ["assigned_to"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "task_categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_layer_fkey"
            columns: ["layer_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_photo_fkey"
            columns: ["task_photo_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      team_members: {
        Row: {
          id: string
          joined_at: string
          role: string
          team_id: string
          user_id: string
        }
        Insert: {
          id?: string
          joined_at?: string
          role?: string
          team_id: string
          user_id: string
        }
        Update: {
          id?: string
          joined_at?: string
          role?: string
          team_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "team_members_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "team_members_team_id_fkey"
            columns: ["team_id"]
            isOneToOne: false
            referencedRelation: "teams_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "team_members_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      teams: {
        Row: {
          company_id: string | null
          created_at: string
          created_by: string
          description: string | null
          id: string
          name: string
          updated_at: string
        }
        Insert: {
          company_id?: string | null
          created_at?: string
          created_by: string
          description?: string | null
          id?: string
          name: string
          updated_at?: string
        }
        Update: {
          company_id?: string | null
          created_at?: string
          created_by?: string
          description?: string | null
          id?: string
          name?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "teams_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "teams_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "teams_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_access_grants: {
        Row: {
          access_level: string
          created_at: string
          expires_at: string | null
          granted_by: string
          granted_to: string
          id: string
          revoked_at: string | null
          tool_id: string
        }
        Insert: {
          access_level?: string
          created_at?: string
          expires_at?: string | null
          granted_by: string
          granted_to: string
          id?: string
          revoked_at?: string | null
          tool_id: string
        }
        Update: {
          access_level?: string
          created_at?: string
          expires_at?: string | null
          granted_by?: string
          granted_to?: string
          id?: string
          revoked_at?: string | null
          tool_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_access_grants_granted_by_fkey"
            columns: ["granted_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_access_grants_granted_to_fkey"
            columns: ["granted_to"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_access_grants_tool_id_fkey"
            columns: ["tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_bundles: {
        Row: {
          company_id: string | null
          created_at: string
          created_by: string
          icon: string | null
          id: string
          name: string
          qr_code: string | null
          updated_at: string
        }
        Insert: {
          company_id?: string | null
          created_at?: string
          created_by: string
          icon?: string | null
          id?: string
          name: string
          qr_code?: string | null
          updated_at?: string
        }
        Update: {
          company_id?: string | null
          created_at?: string
          created_by?: string
          icon?: string | null
          id?: string
          name?: string
          qr_code?: string | null
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_bundles_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_bundles_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_bundles_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_categories: {
        Row: {
          color: string | null
          company_id: string | null
          created_at: string
          created_by: string
          icon: string | null
          id: string
          name: string
          sort_order: number
          updated_at: string
        }
        Insert: {
          color?: string | null
          company_id?: string | null
          created_at?: string
          created_by: string
          icon?: string | null
          id?: string
          name: string
          sort_order?: number
          updated_at?: string
        }
        Update: {
          color?: string | null
          company_id?: string | null
          created_at?: string
          created_by?: string
          icon?: string | null
          id?: string
          name?: string
          sort_order?: number
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_categories_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_categories_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_categories_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_inspection_templates: {
        Row: {
          created_at: string
          created_by: string
          default_reminder_days: number
          fields: Json
          id: string
          name: string
          tool_id: string
          updated_at: string
        }
        Insert: {
          created_at?: string
          created_by: string
          default_reminder_days?: number
          fields?: Json
          id?: string
          name: string
          tool_id: string
          updated_at?: string
        }
        Update: {
          created_at?: string
          created_by?: string
          default_reminder_days?: number
          fields?: Json
          id?: string
          name?: string
          tool_id?: string
          updated_at?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_inspection_templates_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_inspection_templates_tool_id_fkey"
            columns: ["tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_inspections: {
        Row: {
          created_at: string
          id: string
          next_inspection_due: string | null
          performed_at: string
          performed_by: string
          photo_urls: string[] | null
          reminder_identifier: string | null
          state: Json
          template_id: string
          tool_id: string
        }
        Insert: {
          created_at?: string
          id?: string
          next_inspection_due?: string | null
          performed_at?: string
          performed_by: string
          photo_urls?: string[] | null
          reminder_identifier?: string | null
          state?: Json
          template_id: string
          tool_id: string
        }
        Update: {
          created_at?: string
          id?: string
          next_inspection_due?: string | null
          performed_at?: string
          performed_by?: string
          photo_urls?: string[] | null
          reminder_identifier?: string | null
          state?: Json
          template_id?: string
          tool_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_inspections_performed_by_fkey"
            columns: ["performed_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_inspections_template_id_fkey"
            columns: ["template_id"]
            isOneToOne: false
            referencedRelation: "tool_inspection_templates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_inspections_tool_id_fkey"
            columns: ["tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_logs: {
        Row: {
          action: string | null
          id: string
          location: string | null
          notes: string | null
          project_id: string | null
          timestamp: string | null
          tool_id: string
          user_id: string
        }
        Insert: {
          action?: string | null
          id?: string
          location?: string | null
          notes?: string | null
          project_id?: string | null
          timestamp?: string | null
          tool_id: string
          user_id: string
        }
        Update: {
          action?: string | null
          id?: string
          location?: string | null
          notes?: string | null
          project_id?: string | null
          timestamp?: string | null
          tool_id?: string
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "fk_tool_logs_project"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_logs_tool_id_fkey"
            columns: ["tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_tag_assignments: {
        Row: {
          created_at: string
          tag_id: string
          tool_id: string
        }
        Insert: {
          created_at?: string
          tag_id: string
          tool_id: string
        }
        Update: {
          created_at?: string
          tag_id?: string
          tool_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_tag_assignments_tag_id_fkey"
            columns: ["tag_id"]
            isOneToOne: false
            referencedRelation: "tool_tags"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_tag_assignments_tool_id_fkey"
            columns: ["tool_id"]
            isOneToOne: false
            referencedRelation: "tools"
            referencedColumns: ["id"]
          },
        ]
      }
      tool_tags: {
        Row: {
          company_id: string | null
          created_at: string
          created_by: string
          id: string
          name: string
        }
        Insert: {
          company_id?: string | null
          created_at?: string
          created_by: string
          id?: string
          name: string
        }
        Update: {
          company_id?: string | null
          created_at?: string
          created_by?: string
          id?: string
          name?: string
        }
        Relationships: [
          {
            foreignKeyName: "tool_tags_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_tags_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tool_tags_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      tools: {
        Row: {
          assigned_to: string | null
          bundle_id: string | null
          category_id: string | null
          company_id: string | null
          condition: string | null
          created_at: string | null
          created_by: string | null
          current_value: number | null
          id: string
          image_url: string | null
          last_maintenance_date: string | null
          manufacturer: string | null
          model_name: string | null
          name: string
          next_maintenance_date: string | null
          notes: string | null
          photo_url: string | null
          project_id: string | null
          purchase_price: number | null
          qr_code: string | null
          serial_number: string | null
          status: string | null
          tag_names: string[] | null
          warranty_expiry: string | null
        }
        Insert: {
          assigned_to?: string | null
          bundle_id?: string | null
          category_id?: string | null
          company_id?: string | null
          condition?: string | null
          created_at?: string | null
          created_by?: string | null
          current_value?: number | null
          id?: string
          image_url?: string | null
          last_maintenance_date?: string | null
          manufacturer?: string | null
          model_name?: string | null
          name: string
          next_maintenance_date?: string | null
          notes?: string | null
          photo_url?: string | null
          project_id?: string | null
          purchase_price?: number | null
          qr_code?: string | null
          serial_number?: string | null
          status?: string | null
          tag_names?: string[] | null
          warranty_expiry?: string | null
        }
        Update: {
          assigned_to?: string | null
          bundle_id?: string | null
          category_id?: string | null
          company_id?: string | null
          condition?: string | null
          created_at?: string | null
          created_by?: string | null
          current_value?: number | null
          id?: string
          image_url?: string | null
          last_maintenance_date?: string | null
          manufacturer?: string | null
          model_name?: string | null
          name?: string
          next_maintenance_date?: string | null
          notes?: string | null
          photo_url?: string | null
          project_id?: string | null
          purchase_price?: number | null
          qr_code?: string | null
          serial_number?: string | null
          status?: string | null
          tag_names?: string[] | null
          warranty_expiry?: string | null
        }
        Relationships: [
          {
            foreignKeyName: "tools_bundle_id_fkey"
            columns: ["bundle_id"]
            isOneToOne: false
            referencedRelation: "tool_bundles"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tools_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "tool_categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tools_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tools_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tools_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tools_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      user_credentials: {
        Row: {
          created_at: string | null
          description: string | null
          expiry_date: string | null
          file_name: string
          file_path: string
          file_size: number | null
          file_type: string
          id: string
          issue_date: string | null
          issuing_organization: string | null
          title: string
          updated_at: string | null
          user_id: string
        }
        Insert: {
          created_at?: string | null
          description?: string | null
          expiry_date?: string | null
          file_name: string
          file_path: string
          file_size?: number | null
          file_type: string
          id?: string
          issue_date?: string | null
          issuing_organization?: string | null
          title: string
          updated_at?: string | null
          user_id: string
        }
        Update: {
          created_at?: string | null
          description?: string | null
          expiry_date?: string | null
          file_name?: string
          file_path?: string
          file_size?: number | null
          file_type?: string
          id?: string
          issue_date?: string | null
          issuing_organization?: string | null
          title?: string
          updated_at?: string | null
          user_id?: string
        }
        Relationships: [
          {
            foreignKeyName: "user_credentials_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      users: {
        Row: {
          avatar_url: string | null
          bio: string | null
          company_name: string | null
          created_at: string | null
          date_of_birth: string | null
          deactivated_at: string | null
          department: string | null
          email: string
          first_name: string | null
          id: string
          is_active: boolean | null
          last_name: string | null
          phone_number: string | null
          position: string | null
          role: string
          start_date: string | null
          updated_at: string | null
        }
        Insert: {
          avatar_url?: string | null
          bio?: string | null
          company_name?: string | null
          created_at?: string | null
          date_of_birth?: string | null
          deactivated_at?: string | null
          department?: string | null
          email: string
          first_name?: string | null
          id: string
          is_active?: boolean | null
          last_name?: string | null
          phone_number?: string | null
          position?: string | null
          role?: string
          start_date?: string | null
          updated_at?: string | null
        }
        Update: {
          avatar_url?: string | null
          bio?: string | null
          company_name?: string | null
          created_at?: string | null
          date_of_birth?: string | null
          deactivated_at?: string | null
          department?: string | null
          email?: string
          first_name?: string | null
          id?: string
          is_active?: boolean | null
          last_name?: string | null
          phone_number?: string | null
          position?: string | null
          role?: string
          start_date?: string | null
          updated_at?: string | null
        }
        Relationships: []
      }
    }
    Views: {
      chats_with_last_message: {
        Row: {
          created_at: string | null
          created_by: string | null
          id: string | null
          is_archived: boolean | null
          last_message_at: string | null
          last_message_content: string | null
          title: string | null
          updated_at: string | null
        }
        Relationships: [
          {
            foreignKeyName: "chats_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      company_with_counts: {
        Row: {
          created_at: string | null
          created_by: string | null
          id: string | null
          image_url: string | null
          is_active: boolean | null
          member_count: number | null
          name: string | null
          slug: string | null
          updated_at: string | null
        }
        Relationships: [
          {
            foreignKeyName: "companies_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      shared_tasks_detailed: {
        Row: {
          actual_hours: number | null
          annotation_x: number | null
          annotation_y: number | null
          assigned_full_name: string | null
          assigned_to: string | null
          category_color: string | null
          category_icon: string | null
          category_id: string | null
          category_name: string | null
          completed_at: string | null
          created_at: string | null
          created_by: string | null
          creator_full_name: string | null
          dependencies: string | null
          description: string | null
          due_date: string | null
          estimated_hours: number | null
          id: string | null
          instructions: string | null
          is_active: boolean | null
          layer_id: string | null
          location: string | null
          materials_needed: string | null
          priority: string | null
          progress: number | null
          project_id: string | null
          project_location: string | null
          project_name: string | null
          safety_requirements: string | null
          status: string | null
          task_photo_id: string | null
          template_id: string | null
          title: string | null
          updated_at: string | null
          user_id: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_tasks_template_id"
            columns: ["template_id"]
            isOneToOne: false
            referencedRelation: "task_templates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "task_collaborators_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_assigned_to_fkey"
            columns: ["assigned_to"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "task_categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_layer_fkey"
            columns: ["layer_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_photo_fkey"
            columns: ["task_photo_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      task_statistics: {
        Row: {
          active_tasks: number | null
          completed_tasks: number | null
          overdue_tasks: number | null
          project_id: string | null
          total_tasks: number | null
          upcoming_tasks: number | null
          urgent_tasks: number | null
        }
        Relationships: [
          {
            foreignKeyName: "tasks_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      tasks_detailed: {
        Row: {
          actual_hours: number | null
          annotation_x: number | null
          annotation_y: number | null
          assigned_full_name: string | null
          assigned_to: string | null
          category_color: string | null
          category_icon: string | null
          category_id: string | null
          category_name: string | null
          completed_at: string | null
          created_at: string | null
          created_by: string | null
          creator_full_name: string | null
          dependencies: string | null
          description: string | null
          due_date: string | null
          estimated_hours: number | null
          id: string | null
          instructions: string | null
          is_active: boolean | null
          layer_id: string | null
          location: string | null
          materials_needed: string | null
          priority: string | null
          progress: number | null
          project_id: string | null
          project_location: string | null
          project_name: string | null
          safety_requirements: string | null
          status: string | null
          task_photo_id: string | null
          template_id: string | null
          title: string | null
          updated_at: string | null
        }
        Relationships: [
          {
            foreignKeyName: "fk_tasks_template_id"
            columns: ["template_id"]
            isOneToOne: false
            referencedRelation: "task_templates"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_assigned_to_fkey"
            columns: ["assigned_to"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_category_id_fkey"
            columns: ["category_id"]
            isOneToOne: false
            referencedRelation: "task_categories"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_layer_fkey"
            columns: ["layer_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_photo_fkey"
            columns: ["task_photo_id"]
            isOneToOne: false
            referencedRelation: "project_drawings"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "tasks_project_id_fkey"
            columns: ["project_id"]
            isOneToOne: false
            referencedRelation: "projects"
            referencedColumns: ["id"]
          },
        ]
      }
      teams_with_counts: {
        Row: {
          company_id: string | null
          created_at: string | null
          created_by: string | null
          description: string | null
          id: string | null
          member_count: number | null
          name: string | null
          updated_at: string | null
        }
        Relationships: [
          {
            foreignKeyName: "teams_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "companies"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "teams_company_id_fkey"
            columns: ["company_id"]
            isOneToOne: false
            referencedRelation: "company_with_counts"
            referencedColumns: ["id"]
          },
          {
            foreignKeyName: "teams_created_by_fkey"
            columns: ["created_by"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
      user_points_totals: {
        Row: {
          first_event_at: string | null
          last_event_at: string | null
          total_points: number | null
          user_id: string | null
        }
        Relationships: [
          {
            foreignKeyName: "points_events_user_id_fkey"
            columns: ["user_id"]
            isOneToOne: false
            referencedRelation: "users"
            referencedColumns: ["id"]
          },
        ]
      }
    }
    Functions: {
      accept_company_invitation: { Args: { p_token: string }; Returns: Json }
      accept_task_invite: { Args: { invite_token: string }; Returns: undefined }
      approve_join_request: {
        Args: { p_request_id: string; p_role?: string; p_team_id?: string }
        Returns: Json
      }
      award_points: {
        Args: { p_event_type: string; p_metadata?: Json; p_user_id: string }
        Returns: {
          event_type: string
          id: string
          metadata: Json
          occurred_at: string
          points: number
          user_id: string
        }
        SetofOptions: {
          from: "*"
          to: "points_events"
          isOneToOne: true
          isSetofReturn: false
        }
      }
      can_view_user: {
        Args: { p_user_id: string; p_viewer_id?: string }
        Returns: boolean
      }
      deactivate_user: { Args: { uid: string }; Returns: undefined }
      decline_task_invite: {
        Args: { invite_token: string }
        Returns: undefined
      }
      delete_user_cascade: { Args: { uid: string }; Returns: undefined }
      deny_join_request: {
        Args: { p_reason?: string; p_request_id: string }
        Returns: Json
      }
      ensure_user_self: { Args: never; Returns: undefined }
      is_admin: { Args: { user_id?: string }; Returns: boolean }
      is_chat_creator: { Args: { _chat_id: string }; Returns: boolean }
      is_chat_participant: { Args: { _chat_id: string }; Returns: boolean }
      is_developer: { Args: never; Returns: boolean }
      is_task_member: {
        Args: { p_task_id: string; p_user_id?: string }
        Returns: boolean
      }
      reactivate_user: { Args: { uid: string }; Returns: undefined }
      resolve_scanned_tool: { Args: { p_qr_code: string }; Returns: Json }
      share_tool: {
        Args: {
          p_access_level?: string
          p_expires_in_days?: number
          p_tool_id: string
          p_user_id: string
        }
        Returns: Json
      }
      user_has_bundle_access: { Args: { bid: string }; Returns: boolean }
      user_has_tool_grant: { Args: { tid: string }; Returns: boolean }
      user_has_tool_grant_write: { Args: { tid: string }; Returns: boolean }
      user_in_company: { Args: { cid: string }; Returns: boolean }
    }
    Enums: {
      squad_role: "lead" | "member"
      team_role: "leader" | "member"
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
  public: {
    Tables: {
      swap_requests: {
        Row: {
          created_at: string | null
          current_holder_id: string
          id: string
          message: string | null
          requester_id: string
          responded_at: string | null
          response_message: string | null
          status: string
          tenant_id: string | null
          tool_ids: string[]
        }
        Insert: {
          created_at?: string | null
          current_holder_id: string
          id?: string
          message?: string | null
          requester_id: string
          responded_at?: string | null
          response_message?: string | null
          status?: string
          tenant_id?: string | null
          tool_ids: string[]
        }
        Update: {
          created_at?: string | null
          current_holder_id?: string
          id?: string
          message?: string | null
          requester_id?: string
          responded_at?: string | null
          response_message?: string | null
          status?: string
          tenant_id?: string | null
          tool_ids?: string[]
        }
        Relationships: []
      }
    }
    Views: {
      [_ in never]: never
    }
    Functions: {
      cleanup_old_notifications: { Args: never; Returns: undefined }
      get_avatar_url: { Args: { user_id: string }; Returns: string }
      get_credential_url: { Args: { file_path: string }; Returns: string }
      update_user_avatar: {
        Args: { new_avatar_path: string; user_id: string }
        Returns: boolean
      }
    }
    Enums: {
      [_ in never]: never
    }
    CompositeTypes: {
      [_ in never]: never
    }
  }
}

type DatabaseWithoutInternals = Omit<Database, "__InternalSupabase">

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] &
        DefaultSchema["Views"])
    ? (DefaultSchema["Tables"] &
        DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
        Row: infer R
      }
      ? R
      : never
    : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Insert: infer I
      }
      ? I
      : never
    : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never,
> = DefaultSchemaTableNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
    ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
        Update: infer U
      }
      ? U
      : never
    : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never,
> = DefaultSchemaEnumNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
    ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
    : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never,
> = PublicCompositeTypeNameOrOptions extends {
  schema: keyof DatabaseWithoutInternals
}
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
    ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
    : never

export const Constants = {
  api: {
    Enums: {
      squad_role: ["lead", "member"],
      team_role: ["leader", "member"],
    },
  },
  public: {
    Enums: {},
  },
} as const
