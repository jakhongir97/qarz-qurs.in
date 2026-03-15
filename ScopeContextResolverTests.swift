import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Scope Context Resolver")
struct ScopeContextResolverTests {
    @Test("Invite payload resolves nested scope context from data envelope")
    func testResolveContextFromDataEnvelope() throws {
        let payload = try JSONSerialization.data(withJSONObject: [
            "data": [
                "scope_type": "group",
                "scope_id": 42
            ]
        ])

        #expect(ScopeContextResolver.resolveContext(from: payload) == .group(42))
    }

    @Test("Push userInfo resolves nested scope context from APNs data payload")
    func testResolveContextFromPushUserInfo() {
        let userInfo: [AnyHashable: Any] = [
            "aps": [
                "alert": [
                    "title": "Qarz Qurs",
                    "body": "A member created an expense."
                ]
            ],
            "data": [
                "scope_type": "pair",
                "scope_id": 11,
                "entity_type": "expense"
            ]
        ]

        #expect(ScopeContextResolver.resolveContext(fromUserInfo: userInfo) == .pair(11))
    }

    @Test("Push userInfo resolves detailed notification route from APNs data payload")
    func testResolvePushRouteFromUserInfo() {
        let userInfo: [AnyHashable: Any] = [
            "aps": [
                "alert": [
                    "title": "Qarz Qurs",
                    "body": "A member finalized an expense bundle."
                ]
            ],
            "data": [
                "type": "expense_bundle.finalized",
                "scope_type": "group",
                "scope_id": 9,
                "actor_id": 3,
                "entity_type": "expense_bundle",
                "entity_id": 17,
                "payload": [
                    "title": "Trip costs"
                ]
            ]
        ]

        let route = ScopeContextResolver.resolvePushRoute(fromUserInfo: userInfo)
        #expect(route?.context == .group(9))
        #expect(route?.eventType == "expense_bundle.finalized")
        #expect(route?.entity?.kind == .expenseBundle)
        #expect(route?.entity?.id == 17)
        #expect(route?.actorId == 3)
        #expect(route?.payload?["title"] == .string("Trip costs"))
    }
}
