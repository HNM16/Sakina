CREATE TABLE "deleted_files" (
	"key" text PRIMARY KEY NOT NULL,
	"at" timestamp with time zone DEFAULT now() NOT NULL,
	"removed_at" timestamp with time zone
);
--> statement-breakpoint
CREATE TABLE "hidden_messages" (
	"user_id" uuid NOT NULL,
	"chat_id" uuid NOT NULL,
	"seq" bigint NOT NULL,
	"hide_seq" bigint NOT NULL,
	"at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "hidden_messages_user_id_chat_id_seq_pk" PRIMARY KEY("user_id","chat_id","seq")
);
--> statement-breakpoint
ALTER TABLE "chat_members" ADD COLUMN "hide_seq" bigint DEFAULT 0 NOT NULL;--> statement-breakpoint
ALTER TABLE "chats" ADD COLUMN "change_seq" bigint DEFAULT 0 NOT NULL;--> statement-breakpoint
ALTER TABLE "messages" ADD COLUMN "change_seq" bigint;--> statement-breakpoint
ALTER TABLE "hidden_messages" ADD CONSTRAINT "hidden_messages_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "hidden_messages" ADD CONSTRAINT "hidden_messages_chat_id_chats_id_fk" FOREIGN KEY ("chat_id") REFERENCES "public"."chats"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE INDEX "deleted_files_waiting_idx" ON "deleted_files" USING btree ("key") WHERE "deleted_files"."removed_at" IS NULL;--> statement-breakpoint
CREATE INDEX "hidden_messages_news_idx" ON "hidden_messages" USING btree ("user_id","chat_id","hide_seq");--> statement-breakpoint
CREATE INDEX "hidden_messages_message_idx" ON "hidden_messages" USING btree ("chat_id","seq");--> statement-breakpoint
CREATE INDEX "messages_change_idx" ON "messages" USING btree ("chat_id","change_seq") WHERE "messages"."change_seq" IS NOT NULL;