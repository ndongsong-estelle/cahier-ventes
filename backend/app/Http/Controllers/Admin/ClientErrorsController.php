<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ClientError;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\View\View;

/** /admin/erreurs : erreurs de l'app regroupées (même empreinte = même bug), les plus fréquentes d'abord. */
class ClientErrorsController extends Controller
{
    public function index(Request $request): View
    {
        $days = in_array((int) $request->query('jours'), [1, 7, 30], true) ? (int) $request->query('jours') : 7;
        $since = now()->subDays($days);

        $groups = ClientError::where('created_at', '>=', $since)
            ->select('fingerprint', 'kind',
                DB::raw('COUNT(*) as total'),
                DB::raw('COUNT(DISTINCT user_id) as users'),
                DB::raw('MAX(occurred_at) as last_at'),
                DB::raw('MAX(message) as message'),
                DB::raw('MAX(screen) as screen'),
                DB::raw('MAX(app_version) as app_version'))
            ->groupBy('fingerprint', 'kind')
            ->orderByDesc('total')
            ->limit(100)
            ->get();

        return view('admin.errors', ['groups' => $groups, 'days' => $days]);
    }

    public function show(string $fingerprint): View
    {
        $occurrences = ClientError::with('user:id,phone')
            ->where('fingerprint', $fingerprint)
            ->latest('occurred_at')
            ->limit(50)
            ->get();
        abort_if($occurrences->isEmpty(), 404);

        return view('admin.error', ['latest' => $occurrences->first(), 'occurrences' => $occurrences]);
    }
}
