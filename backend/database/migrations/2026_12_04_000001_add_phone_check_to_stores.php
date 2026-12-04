<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Moment où le magasin a atteint le seuil de ventes sans numéro vérifié : les ventes faites avant
 * (y compris hors ligne, envoyées plus tard) restent acceptées, les suivantes attendent la vérification.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('stores', function (Blueprint $table) {
            $table->timestamp('phone_check_blocked_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('stores', function (Blueprint $table) {
            $table->dropColumn('phone_check_blocked_at');
        });
    }
};
