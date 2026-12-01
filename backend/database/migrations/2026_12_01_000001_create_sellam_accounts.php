<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** S-02 : comptes Sellam (magasin, rôles, vérification WhatsApp/SMS, réglages à chaud). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('name', 60)->nullable()->after('phone');
            $table->string('pin_hash')->nullable()->change();
            $table->string('shop_name', 60)->nullable()->change();
        });

        Schema::create('settings', function (Blueprint $table) {
            $table->string('key', 60)->primary();
            $table->text('value')->nullable();
            $table->timestamps();
        });

        Schema::create('stores', function (Blueprint $table) {
            $table->id();
            $table->string('name', 80);
            $table->string('phone', 20)->nullable();
            $table->string('address', 160)->nullable();
            $table->string('city', 60)->nullable();
            $table->string('logo_path')->nullable();
            $table->string('plan', 10)->default('essai');
            $table->timestamp('plan_expires_at')->nullable();
            $table->unsignedSmallInteger('max_members')->default(3);
            $table->unsignedInteger('receipt_seq')->default(0);
            $table->timestamps();
        });

        Schema::create('store_user', function (Blueprint $table) {
            $table->id();
            $table->foreignId('store_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('role', 10);
            $table->timestamps();
            $table->unique(['store_id', 'user_id']);
        });

        Schema::create('otp_verifications', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->string('phone', 20)->index();
            $table->string('channel', 10);
            $table->string('code_hash');
            $table->string('status', 10)->default('pending');
            $table->unsignedSmallInteger('attempts')->default(0);
            $table->json('device')->nullable();
            $table->string('wa_message_id')->nullable();
            $table->timestamp('expires_at');
            $table->timestamp('verified_at')->nullable();
            $table->timestamps();
        });

        Schema::create('whatsapp_messages', function (Blueprint $table) {
            $table->string('message_id')->primary();
            $table->string('from', 20)->nullable();
            $table->timestamp('created_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('whatsapp_messages');
        Schema::dropIfExists('otp_verifications');
        Schema::dropIfExists('store_user');
        Schema::dropIfExists('stores');
        Schema::dropIfExists('settings');
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn('name');
        });
    }
};
