CREATE TABLE "handles" (
	"name" text PRIMARY KEY NOT NULL,
	"user_id" uuid,
	"chat_id" uuid,
	"released_at" timestamp with time zone,
	CONSTRAINT "handles_one_holder" CHECK (("handles"."user_id" IS NULL) <> ("handles"."chat_id" IS NULL))
);
--> statement-breakpoint
CREATE TABLE "personal_links" (
	"user_id" uuid PRIMARY KEY NOT NULL,
	"token" text NOT NULL,
	"created_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "personal_links_token_unique" UNIQUE("token")
);
--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "about" text;--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "name_set_at" timestamp with time zone;--> statement-breakpoint
ALTER TABLE "handles" ADD CONSTRAINT "handles_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "handles" ADD CONSTRAINT "handles_chat_id_chats_id_fk" FOREIGN KEY ("chat_id") REFERENCES "public"."chats"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "personal_links" ADD CONSTRAINT "personal_links_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
CREATE UNIQUE INDEX "handles_user_current_key" ON "handles" USING btree ("user_id") WHERE "handles"."released_at" IS NULL;--> statement-breakpoint
CREATE UNIQUE INDEX "handles_chat_current_key" ON "handles" USING btree ("chat_id") WHERE "handles"."released_at" IS NULL;--> statement-breakpoint
CREATE INDEX "handles_user_idx" ON "handles" USING btree ("user_id");--> statement-breakpoint
CREATE INDEX "handles_chat_idx" ON "handles" USING btree ("chat_id");--> statement-breakpoint
-- The names already given go into the one set. Channels first: theirs are the
-- only ones any route has written.
INSERT INTO "handles" ("name", "chat_id")
  SELECT "username", "id" FROM "chats" WHERE "username" IS NOT NULL
  ON CONFLICT DO NOTHING;--> statement-breakpoint
INSERT INTO "handles" ("name", "user_id")
  SELECT "username", "id" FROM "users" WHERE "username" IS NOT NULL
  ON CONFLICT DO NOTHING;
