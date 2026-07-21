<?php

declare(strict_types=1);

namespace App\Domain\Shared\Support;

use Illuminate\Contracts\Pagination\LengthAwarePaginator;

final class PaginatorResponse
{
    /**
     * @return array{
     *     data: array<int, mixed>,
     *     pagination: array{
     *         current_page: int,
     *         per_page: int,
     *         last_page: int,
     *         total: int,
     *         from: int|null,
     *         to: int|null,
     *         has_more_pages: bool
     *     }
     * }
     */
    public static function format(LengthAwarePaginator $paginator): array
    {
        return [
            'data' => $paginator->items(),
            'pagination' => [
                'current_page' => $paginator->currentPage(),
                'per_page' => $paginator->perPage(),
                'last_page' => $paginator->lastPage(),
                'total' => $paginator->total(),
                'from' => $paginator->firstItem(),
                'to' => $paginator->lastItem(),
                'has_more_pages' => $paginator->hasMorePages(),
            ],
        ];
    }
}
