#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

declare -a LIMITS=(
  "App/QarzQursApp.swift:320"
  "Features/Activity/ActivityView.swift:420"
  "Features/Auth/AuthViews.swift:120"
  "Features/Bundles/BundleDetailView.swift:320"
  "Features/Chats/ChatsView.swift:450"
  "Features/Chats/ChatIntentSheet.swift:320"
  "Features/Chats/MoneyChatBundleSupport.swift:180"
  "Features/Chats/MoneyChatInteractionSupport.swift:220"
  "Features/Chats/MoneyChatParticipantCollectionSupport.swift:220"
  "Features/Chats/MoneyChatParticipantSupport.swift:160"
  "Features/Chats/MoneyChatParticipantTagSupport.swift:140"
  "Features/Chats/MoneyChatPaymentSupport.swift:260"
  "Features/Chats/MoneyChatPaymentTargetSupport.swift:220"
  "Features/Chats/MoneyChatScreenScaffold.swift:220"
  "Features/Chats/MoneyConversationBubble.swift:360"
  "Features/Chats/MoneyConversationContextCard.swift:120"
  "Features/Chats/MoneyConversationFlowComponents.swift:240"
  "Features/Chats/MoneyConversationSummarySheet.swift:220"
  "Features/Chats/MoneyChatPresentationSupport.swift:260"
  "Features/Chats/MoneyChatViewRuntimeSupport.swift:220"
  "Features/Debts/CreateDebtView.swift:420"
  "Features/Debts/CreateDebtSections.swift:220"
  "Features/Debts/DebtDetailView.swift:320"
  "Features/Debts/DebtsViewModel.swift:420"
  "Features/Expenses/CreateExpenseView.swift:420"
  "Features/Expenses/CreateExpenseSections.swift:240"
  "Features/Expenses/ExpensesViewModel.swift:360"
  "Features/Home/BalanceListRow.swift:220"
  "Features/Home/BalanceListView.swift:320"
  "Features/Home/HomeView.swift:420"
  "Features/Profile/APIToolsView.swift:500"
  "Features/Profile/ContactsView.swift:420"
  "Features/Pairs/PairChatView.swift:520"
  "Features/Groups/GroupDetailChatView.swift:600"
  "Features/Groups/GroupDetailView.swift:320"
  "Features/Payments/PayFlowView.swift:420"
  "Features/Payments/PayFlowInputCards.swift:390"
  "Features/Payments/PayFlowReviewCards.swift:220"
  "Features/Payments/PayFlowActionComponents.swift:280"
  "Features/Profile/ProfileView.swift:260"
)

failures=0

check_line_limit() {
  local path="$1"
  local limit="$2"

  if [[ ! -f "$path" ]]; then
    echo "Missing guarded file: $path"
    failures=1
    return
  fi

  local line_count
  line_count="$(wc -l < "$path" | tr -d ' ')"
  if (( line_count > limit )); then
    echo "Line-count guard failed: $path has $line_count lines (limit $limit)"
    failures=1
  else
    echo "OK  $path ($line_count <= $limit)"
  fi
}

check_absent_pattern() {
  local path="$1"
  local pattern="$2"
  local label="$3"

  if rg -q "$pattern" "$path"; then
    echo "Boundary guard failed: $label leaked into $path"
    failures=1
  else
    echo "OK  $label isolated from $path"
  fi
}

for entry in "${LIMITS[@]}"; do
  IFS=":" read -r path limit <<<"$entry"
  check_line_limit "$path" "$limit"
done

check_absent_pattern \
  "Features/Profile/APIToolsView.swift" \
  "DebugUIState(Route|Fixtures|CatalogRootView|Scene)" \
  "debug catalog internals"

if [[ ! -f "Features/Profile/DebugUIStateCatalog.swift" ]]; then
  echo "Missing debug catalog file: Features/Profile/DebugUIStateCatalog.swift"
  failures=1
elif ! rg -q '^#if DEBUG$' "Features/Profile/DebugUIStateCatalog.swift"; then
  echo "Boundary guard failed: Features/Profile/DebugUIStateCatalog.swift must remain debug-gated"
  failures=1
else
  echo "OK  Features/Profile/DebugUIStateCatalog.swift is debug-gated"
fi

if (( failures != 0 )); then
  echo "Architecture guard failed."
  exit 1
fi

echo "Architecture guard passed."
