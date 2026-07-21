<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Groups\Models\Group;
use Illuminate\Support\Collection;

final class ListGroupMembersAction
{
    /**
     * Return all members of the given group with related user loaded.
     */
    public function execute(Group $group): Collection
    {
        $group->load([
            'members',
            'members.user:id,first_name,last_name',
        ]);

        return $group->members;
    }
}
