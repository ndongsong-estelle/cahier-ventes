<?php

use App\Http\Controllers\Auth\AuthController;
use App\Http\Controllers\Auth\VerificationController;
use App\Http\Controllers\BackupController;
use App\Http\Controllers\ConfigController;
use App\Http\Controllers\CustomerController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\ExportController;
use App\Http\Controllers\InvitationController;
use App\Http\Controllers\InvoiceController;
use App\Http\Controllers\MeController;
use App\Http\Controllers\MediaController;
use App\Http\Controllers\ProductController;
use App\Http\Controllers\SaleController;
use App\Http\Controllers\StockController;
use App\Http\Controllers\StoreController;
use App\Http\Controllers\TelemetryController;
use Illuminate\Support\Facades\Route;

Route::get('media/{path}', [MediaController::class, 'show'])->where('path', '.*')->name('media')->middleware('signed');
Route::get('auth/config', [VerificationController::class, 'config']);
Route::get('auth/whatsapp/status/{id}', [VerificationController::class, 'whatsappStatus'])->middleware('throttle:otp-poll');
Route::get('webhook/whatsapp', [VerificationController::class, 'webhookVerify']);
Route::post('webhook/whatsapp', [VerificationController::class, 'webhook']);

Route::middleware('throttle:public')->group(function () {
    Route::post('auth/check', [AuthController::class, 'check']);
    Route::post('auth/register', [AuthController::class, 'register']);
    Route::post('auth/login', [AuthController::class, 'login']);
    Route::post('auth/whatsapp/init', [VerificationController::class, 'whatsappInit'])->middleware('throttle:otp-send');
    Route::post('auth/whatsapp/simulate', [VerificationController::class, 'simulate']);
    Route::post('auth/sms/send', [VerificationController::class, 'smsSend'])->middleware('throttle:otp-send');
    Route::post('auth/sms/verify', [VerificationController::class, 'smsVerify'])->middleware('throttle:otp-verify');
});

Route::middleware(['auth:sanctum', 'touch.device', 'throttle:user'])->group(function () {
    Route::post('auth/logout', [AuthController::class, 'logout']);
    Route::post('auth/pin', [AuthController::class, 'changePin']);
    Route::get('me', [MeController::class, 'show']);
    Route::patch('me', [MeController::class, 'update']);
    Route::delete('me', [MeController::class, 'destroy']);
    Route::get('config', [ConfigController::class, 'show']);
    Route::post('backups', [BackupController::class, 'store']);
    Route::get('backups/latest', [BackupController::class, 'latest']);
    Route::get('backups/{id}/file', [BackupController::class, 'file']);
    Route::get('invitations', [InvitationController::class, 'index']);
    Route::post('invitations/{id}/accept', [InvitationController::class, 'accept']);
    Route::post('invitations/{id}/decline', [InvitationController::class, 'decline']);

    Route::get('stores/current', [StoreController::class, 'show'])->middleware('store');
    Route::middleware('store:store.update')->group(function () {
        Route::put('stores/current', [StoreController::class, 'update']);
        Route::post('stores/current/logo', [StoreController::class, 'logo']);
        Route::delete('stores/current/logo', [StoreController::class, 'deleteLogo']);
    });
    Route::middleware('store:members.manage')->group(function () {
        Route::get('stores/current/members', [StoreController::class, 'members']);
        Route::post('stores/current/invitations', [StoreController::class, 'invite']);
        Route::delete('stores/current/invitations/{id}', [StoreController::class, 'cancelInvitation']);
        Route::put('stores/current/members/{userId}', [StoreController::class, 'updateMember']);
        Route::delete('stores/current/members/{userId}', [StoreController::class, 'removeMember']);
    });

    Route::middleware('store:products.view')->group(function () {
        Route::get('products', [ProductController::class, 'index']);
        Route::get('products/{id}', [ProductController::class, 'show']);
        Route::get('categories', [ProductController::class, 'categories']);
    });
    Route::middleware('store:products.create')->group(function () {
        Route::post('products', [ProductController::class, 'store']);
        Route::post('products/{id}/photo', [ProductController::class, 'photo']);
    });
    Route::middleware('store:products.update')->group(function () {
        Route::put('products/{id}', [ProductController::class, 'update']);
        Route::delete('products/{id}', [ProductController::class, 'archive']);
    });
    Route::middleware('store:stock.adjust')->group(function () {
        Route::get('stock/movements', [StockController::class, 'index']);
        Route::post('stock/movements', [StockController::class, 'store']);
    });

    Route::middleware('store:sales.create')->group(function () {
        Route::get('sales', [SaleController::class, 'index']);
        Route::get('sales/{id}', [SaleController::class, 'show']);
        Route::post('sales', [SaleController::class, 'store']);
        Route::get('invoices/{id}/pdf', [InvoiceController::class, 'pdf']);
    });
    Route::post('sales/{id}/payments', [SaleController::class, 'pay'])->middleware('store:payments.create');
    Route::get('dashboard', [DashboardController::class, 'show'])->middleware('store');
    Route::middleware('store:export')->group(function () {
        Route::get('exports/summary.pdf', [ExportController::class, 'summary']);
        Route::get('exports/{type}.csv', [ExportController::class, 'csv']);
    });
    Route::post('sales/{id}/refunds', [SaleController::class, 'refund'])->middleware('store:sales.cancel');
    Route::middleware('store:customers.view')->group(function () {
        Route::get('customers', [CustomerController::class, 'index']);
        Route::get('customers/{id}', [CustomerController::class, 'show']);
        Route::get('customers/{id}/balance', [CustomerController::class, 'balance']);
        Route::get('debts', [CustomerController::class, 'debts']);
    });
    Route::post('customers', [CustomerController::class, 'store'])->middleware('store:customers.create');
    Route::put('customers/{id}', [CustomerController::class, 'update'])->middleware('store:customers.update');
    Route::post('customers/{id}/payments', [CustomerController::class, 'pay'])->middleware('store:payments.create');
    Route::post('sales/{id}/cancel', [SaleController::class, 'cancel'])->middleware('store:sales.cancel');

    Route::post('events', [TelemetryController::class, 'events']);
    Route::post('answers', [TelemetryController::class, 'answers']);
    Route::post('errors', [TelemetryController::class, 'errors']);
});
