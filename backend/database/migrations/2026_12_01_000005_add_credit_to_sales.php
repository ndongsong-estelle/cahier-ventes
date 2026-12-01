<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** S-09 : une vente « à crédit » (reste > 0 à la création) sert au filtre des dettes régularisées. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('sales', function (Blueprint $table) {
            $table->boolean('credit')->default(false)->after('status');
        });
        Schema::table('payments', function (Blueprint $table) {
            $table->string('reason', 160)->nullable()->after('kind');
        });
    }

    public function down(): void
    {
        Schema::table('sales', fn (Blueprint $table) => $table->dropColumn('credit'));
        Schema::table('payments', fn (Blueprint $table) => $table->dropColumn('reason'));
    }
};
