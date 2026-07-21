<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Legal\Models\LegalDocumentVersion;
use App\Http\Controllers\Controller;
use Illuminate\Http\Response;
use Illuminate\Support\Str;

final class DownloadLegalDocumentVersionController extends Controller
{
    public function __invoke(LegalDocumentVersion $legalDocumentVersion): Response
    {
        $legalDocumentVersion->loadMissing('document');

        $document = $legalDocumentVersion->document;
        $fileName = Str::slug($document->code.'-'.$legalDocumentVersion->version).'.pdf';
        $pdf = $this->buildPdf([
            $legalDocumentVersion->title,
            '',
            'Document code: '.$document->code,
            'Type: '.$document->type,
            'Version: '.$legalDocumentVersion->version,
            'Content hash: '.$legalDocumentVersion->content_hash,
            'Requires reacceptance: '.($legalDocumentVersion->requires_reacceptance ? 'yes' : 'no'),
            'Published at: '.($legalDocumentVersion->published_at?->toIso8601String() ?? 'not published'),
            'Effective at: '.($legalDocumentVersion->effective_at?->toIso8601String() ?? 'not set'),
            '',
            'Acceptance text',
            $legalDocumentVersion->acceptance_text ?: 'None',
            '',
            'Body',
            ...explode("\n", $legalDocumentVersion->body),
        ]);

        return response($pdf, 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'attachment; filename="'.$fileName.'"',
            'Content-Length' => (string) strlen($pdf),
        ]);
    }

    /**
     * @param  array<int,string>  $rawLines
     */
    private function buildPdf(array $rawLines): string
    {
        $pages = array_chunk($this->wrapLines($rawLines), 52);
        if ($pages === []) {
            $pages = [['']];
        }

        $objects = [
            1 => '<< /Type /Catalog /Pages 2 0 R >>',
            2 => '',
            3 => '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
        ];
        $kids = [];

        foreach ($pages as $index => $lines) {
            $pageId = 4 + ($index * 2);
            $contentId = $pageId + 1;
            $kids[] = $pageId.' 0 R';
            $content = $this->contentStream($lines);

            $objects[$pageId] = '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents '.$contentId.' 0 R >>';
            $objects[$contentId] = '<< /Length '.strlen($content)." >>\nstream\n".$content."\nendstream";
        }

        $objects[2] = '<< /Type /Pages /Kids ['.implode(' ', $kids).'] /Count '.count($pages).' >>';
        ksort($objects);

        $pdf = "%PDF-1.4\n";
        $offsets = [0];

        foreach ($objects as $id => $object) {
            $offsets[$id] = strlen($pdf);
            $pdf .= $id." 0 obj\n".$object."\nendobj\n";
        }

        $xrefOffset = strlen($pdf);
        $pdf .= "xref\n0 ".(count($objects) + 1)."\n";
        $pdf .= "0000000000 65535 f \n";

        for ($id = 1; $id <= count($objects); $id++) {
            $pdf .= str_pad((string) $offsets[$id], 10, '0', STR_PAD_LEFT)." 00000 n \n";
        }

        return $pdf."trailer\n<< /Size ".(count($objects) + 1)." /Root 1 0 R >>\nstartxref\n".$xrefOffset."\n%%EOF";
    }

    /**
     * @param  array<int,string>  $rawLines
     * @return array<int,string>
     */
    private function wrapLines(array $rawLines): array
    {
        $lines = [];

        foreach ($rawLines as $rawLine) {
            $line = trim(preg_replace('/^#{1,6}\s*/', '', $this->pdfText($rawLine)) ?? '');
            if ($line === '') {
                $lines[] = '';

                continue;
            }

            foreach (explode("\n", wordwrap($line, 92, "\n", true)) as $wrapped) {
                $lines[] = $wrapped;
            }
        }

        return $lines;
    }

    /**
     * @param  array<int,string>  $lines
     */
    private function contentStream(array $lines): string
    {
        $stream = "BT\n/F1 10 Tf\n14 TL\n72 790 Td\n";

        foreach ($lines as $line) {
            $stream .= '('.$this->escapePdfString($line).") Tj\nT*\n";
        }

        return $stream.'ET';
    }

    private function pdfText(string $text): string
    {
        $converted = iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $text);

        return is_string($converted) ? $converted : $text;
    }

    private function escapePdfString(string $text): string
    {
        return str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], $this->pdfText($text));
    }
}
