<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** S-07 : clients (fiche complète en S-09), ventes, lignes, paiements. Rien n'est supprimé ni écrasé. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('customers', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignId('store_id')->constrained()->cascadeOnDelete();
            $table->string('name', 80);
            $table->string('phone', 20)->nullable();
            $table->string('note', 255)->nullable();
            $table->timestamps();
            $table->index(['store_id', 'name']);
        });

        Schema::create('sales', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignId('store_id')->constrained()->cascadeOnDelete();
            $table->string('number', 12);
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignUuid('customer_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedBigInteger('gross');
            $table->string('discount_type', 8)->default('none');
            $table->unsignedBigInteger('discount_value')->default(0);
            $table->unsignedBigInteger('discount')->default(0);
            $table->unsignedBigInteger('net');
            // PAID | PARTIALLY_PAID | UNPAID | CANCELLED (recalculé par le serveur à chaque paiement)
            $table->string('status', 16);
            $table->timestamp('sold_at');
            $table->timestamp('cancelled_at')->nullable();
            $table->foreignId('cancelled_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('cancel_reason', 160)->nullable();
            $table->timestamps();
            $table->unique(['store_id', 'number']);
            $table->index(['store_id', 'sold_at']);
        });

        Schema::create('sale_items', function (Blueprint $table) {
            $table->id();
            $table->foreignUuid('sale_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('product_id')->nullable()->constrained()->nullOnDelete();
            $table->string('name', 120);
            $table->unsignedInteger('unit_price');
            $table->unsignedInteger('purchase_price')->nullable();
            $table->unsignedInteger('quantity');
            $table->unsignedBigInteger('total');
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignId('store_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('sale_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignUuid('customer_id')->nullable()->constrained()->nullOnDelete();
            // Positif = paiement reçu ; négatif = remboursement (opération inverse).
            $table->bigInteger('amount');
            $table->string('method', 16);
            $table->string('kind', 8)->default('payment');
            $table->uuid('group_id')->nullable()->index();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('paid_at');
            $table->timestamps();
            $table->index(['store_id', 'paid_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payments');
        Schema::dropIfExists('sale_items');
        Schema::dropIfExists('sales');
        Schema::dropIfExists('customers');
    }
};
