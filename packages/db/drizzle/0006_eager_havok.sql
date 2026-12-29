CREATE TYPE "public"."report_outcome" AS ENUM('acted', 'stays');--> statement-breakpoint
CREATE TABLE "team_log" (
	"id" bigserial PRIMARY KEY NOT NULL,
	"at" timestamp with time zone DEFAULT now() NOT NULL,
	"by" text NOT NULL,
	"action" text NOT NULL,
	"report_id" uuid,
	"subject_kind" text NOT NULL,
	"subject_id" uuid NOT NULL,
	"note" text NOT NULL,
	"detail" jsonb
);
--> statement-breakpoint
CREATE TABLE "withheld_files" (
	"key" text PRIMARY KEY NOT NULL,
	"at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
ALTER TABLE "chats" ADD COLUMN "taken_down_at" timestamp with time zone;--> statement-breakpoint
ALTER TABLE "devices" ADD COLUMN "signed_in_at" timestamp with time zone;--> statement-breakpoint
ALTER TABLE "handles" ADD COLUMN "withheld" boolean DEFAULT false NOT NULL;--> statement-breakpoint
ALTER TABLE "otp_codes" ADD COLUMN "purpose" text;--> statement-breakpoint
ALTER TABLE "otp_codes" ADD COLUMN "device_id" uuid;--> statement-breakpoint
ALTER TABLE "reports" ADD COLUMN "outcome" "report_outcome";--> statement-breakpoint
CREATE INDEX "team_log_report_idx" ON "team_log" USING btree ("report_id");--> statement-breakpoint
CREATE INDEX "team_log_subject_idx" ON "team_log" USING btree ("subject_kind","subject_id");--> statement-breakpoint
CREATE INDEX "reports_reporter_idx" ON "reports" USING btree ("reporter_id","closed_at");