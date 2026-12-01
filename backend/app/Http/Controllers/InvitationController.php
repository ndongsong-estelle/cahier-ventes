<?php

namespace App\Http\Controllers;

use App\Models\StoreInvitation;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Invitations reçues par l'utilisateur connecté (par son numéro). */
class InvitationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        return response()->json([
            'invitations' => $this->mine($request)->with('store')->latest()->get()->map->toApi(),
        ]);
    }

    public function accept(Request $request, int $id): JsonResponse
    {
        $user = $request->user();
        $invitation = $this->mine($request)->findOrFail($id);

        DB::transaction(function () use ($user, $invitation) {
            // Le magasin créé automatiquement et resté vide laisse la place : le MVP n'affiche qu'un magasin.
            foreach ($user->stores()->get() as $own) {
                if ($own->isUnusedAutoStore()) {
                    $own->delete();
                }
            }
            $invitation->store->users()->syncWithoutDetaching([$user->id => ['role' => $invitation->role]]);
            $invitation->update(['accepted_at' => now()]);
        });

        return response()->json($user->fresh()->meApi());
    }

    public function decline(Request $request, int $id): JsonResponse
    {
        $this->mine($request)->findOrFail($id)->update(['declined_at' => now()]);

        return response()->json(['ok' => true]);
    }

    private function mine(Request $request)
    {
        return StoreInvitation::withoutGlobalScope('store')->pending()->where('phone', $request->user()->phone);
    }
}
