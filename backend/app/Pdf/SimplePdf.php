<?php

namespace App\Pdf;

/**
 * Petit générateur PDF sans dépendance (polices standard Helvetica, encodage WinAnsi pour les accents).
 * Suffisant pour un reçu ou un récapitulatif ; remplaçable par dompdf sans toucher aux contrôleurs.
 */
class SimplePdf
{
    /** Largeurs Helvetica (1/1000 em) pour les caractères 32 à 126. */
    private const WIDTHS = [
        278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556,
        556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556, 1015, 667, 667, 722, 722, 667, 611, 778,
        722, 278, 500, 667, 556, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278,
        278, 278, 469, 556, 333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
        556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584,
    ];

    public const WIDTH = 595.28;   // A4

    public const HEIGHT = 841.89;

    /** @var list<string> contenu de chaque page */
    private array $pages = [];

    private string $current = '';

    private float $y = 0;

    private ?array $jpeg = null;

    public function __construct(public float $margin = 40)
    {
        $this->newPage();
    }

    public function newPage(): void
    {
        if ($this->current !== '') {
            $this->pages[] = $this->current;
        }
        $this->current = '';
        $this->y = self::HEIGHT - $this->margin;
    }

    public function y(): float
    {
        return $this->y;
    }

    public function down(float $points): void
    {
        $this->y -= $points;
        if ($this->y < $this->margin + 20) {
            $this->newPage();
        }
    }

    /** Une ligne de texte. align : left | right | center ; x = bord gauche (ou droit si right). */
    public function text(string $text, float $x, float $size = 11, bool $bold = false, string $align = 'left', array $rgb = [0.18, 0.2, 0.33]): void
    {
        $encoded = self::encode($text);
        $w = self::textWidth($encoded, $size);
        $tx = match ($align) {
            'right' => $x - $w,
            'center' => $x - $w / 2,
            default => $x,
        };
        $this->current .= sprintf(
            "BT %.3F %.3F %.3F rg /%s %.1F Tf %.2F %.2F Td (%s) Tj ET\n",
            $rgb[0], $rgb[1], $rgb[2], $bold ? 'F2' : 'F1', $size, $tx, $this->y, self::escape($encoded)
        );
    }

    /** Ligne horizontale à la position courante. */
    public function rule(array $rgb = [0.9, 0.89, 0.94]): void
    {
        $this->current .= sprintf(
            "%.3F %.3F %.3F RG 0.8 w %.2F %.2F m %.2F %.2F l S\n",
            $rgb[0], $rgb[1], $rgb[2], $this->margin, $this->y, self::WIDTH - $this->margin, $this->y
        );
    }

    /** Image JPEG (logo) en haut à droite de la première page. */
    public function jpeg(string $bytes, float $x, float $y, float $w, float $h): void
    {
        $info = @getimagesizefromstring($bytes);
        if (! $info || ($info[2] ?? null) !== IMAGETYPE_JPEG) {
            return;
        }
        $this->jpeg = ['data' => $bytes, 'w' => $info[0], 'h' => $info[1], 'channels' => $info['channels'] ?? 3];
        $this->current .= sprintf("q %.2F 0 0 %.2F %.2F %.2F cm /Im1 Do Q\n", $w, $h, $x, $y);
    }

    public function output(): string
    {
        $pages = [...$this->pages, $this->current];
        $objects = [];
        $objects[1] = '<< /Type /Catalog /Pages 2 0 R >>';
        $objects[3] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>';
        $objects[4] = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>';
        $next = 5;
        $xobject = '';
        if ($this->jpeg) {
            $j = $this->jpeg;
            $space = $j['channels'] === 4 ? '/DeviceCMYK' : ($j['channels'] === 1 ? '/DeviceGray' : '/DeviceRGB');
            $objects[$next] = "<< /Type /XObject /Subtype /Image /Width {$j['w']} /Height {$j['h']} /ColorSpace $space "
                .'/BitsPerComponent 8 /Filter /DCTDecode /Length '.strlen($j['data'])." >>\nstream\n{$j['data']}\nendstream";
            $xobject = " /XObject << /Im1 $next 0 R >>";
            $next++;
        }
        $kids = [];
        foreach ($pages as $content) {
            $contentId = $next++;
            $pageId = $next++;
            $objects[$contentId] = '<< /Length '.strlen($content)." >>\nstream\n$content\nendstream";
            $objects[$pageId] = sprintf(
                '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %.2F %.2F] /Resources << /Font << /F1 3 0 R /F2 4 0 R >>%s >> /Contents %d 0 R >>',
                self::WIDTH, self::HEIGHT, $xobject, $contentId
            );
            $kids[] = "$pageId 0 R";
        }
        $objects[2] = '<< /Type /Pages /Kids ['.implode(' ', $kids).'] /Count '.count($kids).' >>';
        ksort($objects);

        $pdf = "%PDF-1.4\n%\xE2\xE3\xCF\xD3\n";
        $offsets = [];
        foreach ($objects as $id => $body) {
            $offsets[$id] = strlen($pdf);
            $pdf .= "$id 0 obj\n$body\nendobj\n";
        }
        $xref = strlen($pdf);
        $count = max(array_keys($objects)) + 1;
        $pdf .= "xref\n0 $count\n0000000000 65535 f \n";
        for ($i = 1; $i < $count; $i++) {
            $pdf .= isset($offsets[$i]) ? sprintf("%010d 00000 n \n", $offsets[$i]) : "0000000000 65535 f \n";
        }

        return $pdf."trailer\n<< /Size $count /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n";
    }

    /** UTF-8 → WinAnsi (accents français), espaces insécables gardés. */
    public static function encode(string $text): string
    {
        $text = str_replace(["\u{202F}", "\u{2019}"], [' ', "'"], $text);

        return (string) @iconv('UTF-8', 'Windows-1252//TRANSLIT', $text);
    }

    public static function textWidth(string $encoded, float $size): float
    {
        $w = 0;
        foreach (str_split($encoded) as $c) {
            $o = ord($c);
            $w += ($o >= 32 && $o <= 126) ? self::WIDTHS[$o - 32] : 556;
        }

        return $w * $size / 1000;
    }

    private static function escape(string $s): string
    {
        return str_replace(['\\', '(', ')', "\r", "\n"], ['\\\\', '\\(', '\\)', '', ' '], $s);
    }
}
