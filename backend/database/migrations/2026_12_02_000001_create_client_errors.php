<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Erreurs remontées par l'app mobile (plantages, erreurs d'API inattendues). Effacées au bout de 30 jours. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('client_errors', function (Blueprint $table) {
            $table->uuid('id')->primary(); // généré par l'app : un rapport renvoyé deux fois n'est gardé qu'une fois
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedBigInteger('store_id')->nullable()->index();
            $table->string('device_id', 64)->nullable();
            $table->string('kind', 20);               // flutter | async | api
            $table->string('message', 500);
            $table->text('stack')->nullable();
            $table->string('screen', 120)->nullable();
            $table->json('breadcrumbs')->nullable();   // derniers écrans et actions avant l'erreur
            $table->string('request_id', 36)->nullable();
            $table->string('app_version', 40)->nullable();
            $table->string('platform', 40)->nullable();
            $table->string('locale', 5)->nullable();
            $table->string('fingerprint', 40)->index(); // regroupe les mêmes erreurs dans /admin
            $table->timestamp('occurred_at');
            $table->timestamp('created_at')->nullable()->index();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('client_errors');
    }
};
