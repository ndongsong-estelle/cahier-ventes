<?php

namespace App\Http\Controllers;

use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\Response;

class MediaController extends Controller
{
    /** Route signée : seul un lien remis par l'API ouvre le fichier, pour 12 h. */
    public function show(string $path): Response
    {
        abort_if(str_contains($path, '..') || ! Storage::disk('media')->exists($path), 404);

        return Storage::disk('media')->response($path, null, ['Cache-Control' => 'private, max-age=43200']);
    }
}
