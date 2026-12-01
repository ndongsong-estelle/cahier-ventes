<?php

namespace App\Support;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\Str;

/** Fichiers privés (disque media) : type et taille contrôlés, nom généré, URL signée temporaire. */
class Media
{
    public const RULE = 'image|mimes:jpeg,png,webp|max:3072';

    public static function store(UploadedFile $file, string $folder): string
    {
        $ext = match ($file->getMimeType()) {
            'image/png' => 'png',
            'image/webp' => 'webp',
            default => 'jpg',
        };

        return Storage::disk('media')->putFileAs($folder, $file, Str::uuid().'.'.$ext);
    }

    public static function delete(?string $path): void
    {
        if ($path) {
            Storage::disk('media')->delete($path);
        }
    }

    public static function url(?string $path): ?string
    {
        return $path ? URL::temporarySignedRoute('media', now()->addHours(12), ['path' => $path]) : null;
    }
}
