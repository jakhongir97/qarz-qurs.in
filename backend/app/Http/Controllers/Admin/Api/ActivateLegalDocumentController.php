<?php

declare(strict_types=1);

namespace App\Http\Controllers\Admin\Api;

use App\Domain\Legal\Actions\ActivateLegalDocumentAction;
use App\Domain\Legal\Models\LegalDocument;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;

final class ActivateLegalDocumentController extends Controller
{
    public function __construct(
        private readonly ActivateLegalDocumentAction $activateLegalDocument,
    ) {}

    public function __invoke(LegalDocument $legalDocument): JsonResponse
    {
        $document = $this->activateLegalDocument->execute($legalDocument);

        return response()->json([
            'data' => [
                'id' => $document->id,
                'code' => $document->code,
                'is_active' => true,
            ],
        ]);
    }
}
