<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\Cache;

/** Réglages modifiables à chaud depuis /admin (cache 60 s). */
class Setting extends Model
{
    protected $primaryKey = 'key';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = ['key', 'value'];

    /** Table absente déjà signalée par ce processus (une seule trace, pas une par lecture). */
    private static bool $missingReported = false;

    public static function get(string $key, mixed $default = null): mixed
    {
        try {
            $value = Cache::remember("setting:$key", 60, fn () => static::find($key)?->value ?? '__none__');
        } catch (QueryException $e) {
            // Seul cas toléré : table absente (migrations pas encore lancées) -> valeurs du .env.
            // Toute autre erreur (connexion perdue, délai...) remonte : un raté passager de la base ne doit
            // jamais rebasculer sur le .env, qui pourrait couper la vérification du numéro.
            if (! self::isMissingTable($e)) {
                throw $e;
            }
            if (! self::$missingReported) {
                self::$missingReported = true;
                report($e);
            }

            return $default;
        }

        return $value === '__none__' ? $default : $value;
    }

    /** MySQL : SQLSTATE 42S02 ; SQLite : « no such table » ; PostgreSQL : 42P01. */
    private static function isMissingTable(QueryException $e): bool
    {
        $state = (string) ($e->errorInfo[0] ?? $e->getCode());

        return in_array($state, ['42S02', '42P01'], true)
            || str_contains(strtolower($e->getMessage()), 'no such table');
    }

    public static function put(string $key, mixed $value): void
    {
        static::updateOrCreate(['key' => $key], ['value' => is_bool($value) ? ($value ? '1' : '0') : $value]);
        Cache::forget("setting:$key");
    }

    public static function bool(string $key, bool $default): bool
    {
        $value = static::get($key);

        return $value === null ? $default : $value === '1';
    }
}
