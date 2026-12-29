ALTER TABLE "chat_members" ADD COLUMN "history_after_seq" bigint DEFAULT 0 NOT NULL;--> statement-breakpoint
ALTER TABLE "chats" ADD COLUMN "new_members_see_history" boolean DEFAULT false NOT NULL;