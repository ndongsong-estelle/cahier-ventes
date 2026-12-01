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

    public static function get(string $key, mixed $default = null): mixed
    {
        try {
            $value = Cache::remember("setting:$key", 60, fn () => static::find($key)?->value ?? '__none__');
        } catch (QueryException $e) {
            // Table absente (migrations pas encore lancées) : on garde les valeurs du .env et on le signale.
            report($e);

            return $default;
        }

        return $value === '__none__' ? $default : $value;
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
