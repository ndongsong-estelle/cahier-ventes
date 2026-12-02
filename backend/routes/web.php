<?php

use App\Http\Controllers\Admin\AdminController;
use App\Http\Controllers\Admin\ClientErrorsController;
use App\Http\Controllers\SiteController;
use App\Http\Middleware\AdminOnly;
use Illuminate\Support\Facades\Route;

Route::get('/', [SiteController::class, 'home'])->name('home');
Route::get('/confidentialite', [SiteController::class, 'privacy'])->name('privacy');
Route::get('/en', [SiteController::class, 'home'])->defaults('locale', 'en')->name('home.en');
Route::get('/en/privacy', [SiteController::class, 'privacy'])->defaults('locale', 'en')->name('privacy.en');

Route::prefix('admin')->name('admin.')->group(function () {
    Route::get('login', [AdminController::class, 'loginForm'])->name('login');
    Route::post('login', [AdminController::class, 'login'])->middleware('throttle:5,1');

    Route::middleware(AdminOnly::class)->group(function () {
        Route::get('/', [AdminController::class, 'index'])->name('index');
        Route::post('logout', [AdminController::class, 'logout'])->name('logout');
        Route::get('comptes/{user}', [AdminController::class, 'show'])->name('account');
        Route::post('comptes/{user}/notes', [AdminController::class, 'notes'])->name('notes');
        Route::post('comptes/{user}/code-provisoire', [AdminController::class, 'temporaryPin'])->name('pin');
        Route::delete('comptes/{user}', [AdminController::class, 'destroy'])->name('destroy');
        Route::post('comptes/{user}/numero-verifie', [AdminController::class, 'markVerified'])->name('verified');
        Route::post('magasins/{store}', [AdminController::class, 'store'])->name('store');
        Route::get('reglages', [AdminController::class, 'settings'])->name('settings');
        Route::post('reglages', [AdminController::class, 'saveSettings'])->name('settings.save');
        Route::get('erreurs', [ClientErrorsController::class, 'index'])->name('errors');
        Route::get('erreurs/{fingerprint}', [ClientErrorsController::class, 'show'])->name('error')->where('fingerprint', '[0-9a-f]{40}');
    });
});
