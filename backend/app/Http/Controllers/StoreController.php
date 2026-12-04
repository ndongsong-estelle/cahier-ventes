<?php

namespace App\Http\Controllers;

use App\Models\Store;
use App\Models\StoreInvitation;
use App\Models\User;
use App\Support\ApiError;
use App\Support\CurrentStore;
use App\Support\Media;
use App\Support\Permissions;
use App\Support\PhoneNumber;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Magasin courant, collaborateurs et invitations (01 §5, §6 ; 03 Compte). */
class StoreController extends Controller
{
    public function show(): JsonResponse
    {
        return response()->json($this->payload(CurrentStore::get()));
    }

    public function update(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => 'sometimes|required|string|min:2|max:80',
            'phone' => 'sometimes|nullable|string|max:20',
            'address' => 'sometimes|nullable|string|max:160',
            'city' => 'sometimes|nullable|string|max:60',
        ]);
        if (! empty($data['phone'])) {
            $data['phone'] = PhoneNumber::normalizeCameroon($data['phone']);
            if (! $data['phone']) {
                return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
            }
        }
        $store = CurrentStore::get();
        $store->update(array_map(fn ($v) => is_string($v) ? trim($v) : $v, $data));

        return response()->json($this->payload($store));
    }

    public function logo(Request $request): JsonResponse
    {
        $request->validate(['logo' => 'required|'.Media::RULE]);
        $store = CurrentStore::get();
        $old = $store->logo_path;
        $store->forceFill(['logo_path' => Media::store($request->file('logo'), "stores/{$store->id}")])->save();
        Media::delete($old);

        return response()->json($this->payload($store));
    }

    public function deleteLogo(): JsonResponse
    {
        $store = CurrentStore::get();
        Media::delete($store->logo_path);
        $store->forceFill(['logo_path' => null])->save();

        return response()->json($this->payload($store));
    }

    public function members(): JsonResponse
    {
        $store = CurrentStore::get();

        return response()->json([
            'members' => $store->users()->orderBy('store_user.id')->get()->map(fn (User $u) => [
                'id' => $u->id, 'phone' => $u->phone, 'name' => $u->name, 'role' => $u->pivot->role,
            ]),
            'invitations' => StoreInvitation::with('store')->pending()->latest()->get()->map->toApi(),
            'max_members' => $store->max_members,
        ]);
    }

    public function invite(Request $request): JsonResponse
    {
        $data = $request->validate([
            'phone' => 'required|string|max:20',
            'role' => 'required|in:'.Store::MANAGER.','.Store::SELLER,
        ]);
        $phone = PhoneNumber::normalizeCameroon($data['phone']);
        if (! $phone) {
            return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
        }
        $store = CurrentStore::get();
        // Partager l'accès au magasin : seulement avec un numéro de propriétaire vérifié.
        if (! $store->ownerVerified()) {
            return ApiError::make('phone_unverified', 'Vérifiez le numéro du propriétaire sur WhatsApp avant d’inviter quelqu’un.', 403);
        }
        if ($store->users()->where('phone', $phone)->exists()) {
            return ApiError::make('already_member', 'Cette personne fait déjà partie du magasin.', 409);
        }
        $taken = $store->users()->count() + StoreInvitation::pending()->where('phone', '!=', $phone)->count();
        if ($taken >= $store->max_members) {
            return ApiError::make('members_limit', __('Votre abonnement permet :n personnes au plus.', ['n' => $store->max_members]), 422);
        }

        StoreInvitation::pending()->where('phone', $phone)->update(['declined_at' => now()]);
        $invitation = StoreInvitation::create([
            'phone' => $phone,
            'role' => $data['role'],
            'invited_by' => $request->user()->id,
            'expires_at' => now()->addDays(7),
        ]);

        return response()->json(['invitation' => $invitation->load('store')->toApi()], 201);
    }

    public function cancelInvitation(int $id): JsonResponse
    {
        $invitation = StoreInvitation::pending()->findOrFail($id);
        $invitation->update(['declined_at' => now()]);

        return response()->json(['ok' => true]);
    }

    public function updateMember(Request $request, int $userId): JsonResponse
    {
        $data = $request->validate(['role' => 'required|in:'.Store::MANAGER.','.Store::SELLER]);
        $member = $this->member($request, $userId);
        if ($member instanceof JsonResponse) {
            return $member;
        }
        CurrentStore::get()->users()->updateExistingPivot($member->id, ['role' => $data['role']]);

        return $this->members();
    }

    public function removeMember(Request $request, int $userId): JsonResponse
    {
        $member = $this->member($request, $userId);
        if ($member instanceof JsonResponse) {
            return $member;
        }
        CurrentStore::get()->users()->detach($member->id);
        $member->tokens()->delete();

        return $this->members();
    }

    private function member(Request $request, int $userId): User|JsonResponse
    {
        $member = CurrentStore::get()->users()->whereKey($userId)->first();
        abort_if(! $member, 404);
        if ($member->id === $request->user()->id || $member->pivot->role === Store::OWNER) {
            return ApiError::make('owner_locked', 'Le propriétaire ne peut pas être modifié ici.', 422);
        }

        return $member;
    }

    private function payload(Store $store): array
    {
        $role = CurrentStore::role();

        return [
            'store' => $store->toApi() + ['logo_url' => Media::url($store->logo_path)],
            'role' => $role,
            'permissions' => Permissions::for($role),
        ];
    }
}
