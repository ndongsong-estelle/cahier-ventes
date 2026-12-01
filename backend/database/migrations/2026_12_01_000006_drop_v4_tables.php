<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** S-14 : tables de la v4 retirées (copies du cahier, suivi d'usage, ancien OTP) ; nom de boutique passé au magasin. */
return new class extends Migration
{
    public function up(): void
    {
        foreach (['otp_codes', 'backups', 'events', 'answers', 'app_errors', 'questions'] as $table) {
            Schema::dropIfExists($table);
        }
        if (Schema::hasColumn('users', 'shop_name')) {
            Schema::table('users', fn (Blueprint $table) => $table->dropColumn('shop_name'));
        }
    }

    public function down(): void
    {
        Schema::table('users', fn (Blueprint $table) => $table->string('shop_name', 60)->nullable());
    }
};
