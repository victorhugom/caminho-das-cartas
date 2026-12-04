## Cross-language compatibility of the MCP auth primitives (addons/godot_mcp/mcp_auth.gd).
## The expected values are the SAME known-answer vectors asserted by the Node server tests
## (tests/auth.test.ts in the pinned server), so a mismatch between the two sides fails here.
extends GdUnitTestSuite

const McpAuth := preload("res://addons/godot_mcp/mcp_auth.gd")

const TOKEN := "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
const SN := "1111111111111111111111111111111111111111111111111111111111111111"
const CN := "2222222222222222222222222222222222222222222222222222222222222222"


func test_known_answer_vectors_match_the_node_server() -> void:
	assert_str(McpAuth.client_proof(TOKEN, SN, CN)).is_equal(
		"9fcf48b724eaf5c46ddc2e63b750c9fc090c5928962adad11af1ad3f5b27aed9"
	)
	assert_str(McpAuth.server_proof(TOKEN, SN, CN)).is_equal(
		"46ddc838e9b1d48626146d839cf26cec27000a19d6fa74eba53fcd2724543329"
	)


func test_client_and_server_proofs_differ() -> void:
	assert_str(McpAuth.client_proof(TOKEN, SN, CN)).is_not_equal(McpAuth.server_proof(TOKEN, SN, CN))


func test_nonce_is_64_hex_and_unique() -> void:
	var a := McpAuth.new_nonce()
	assert_bool(McpAuth.is_valid_nonce(a)).is_true()
	assert_str(McpAuth.new_nonce()).is_not_equal(a)


func test_nonce_validation_rejects_garbage() -> void:
	assert_bool(McpAuth.is_valid_nonce("zz")).is_false()
	assert_bool(McpAuth.is_valid_nonce(42)).is_false()
	assert_bool(McpAuth.is_valid_nonce("g".repeat(64))).is_false()
	assert_bool(McpAuth.is_valid_nonce("ab".repeat(33))).is_false()


func test_constant_time_equals() -> void:
	assert_bool(McpAuth.constant_time_equals("abc", "abc")).is_true()
	assert_bool(McpAuth.constant_time_equals("abc", "abd")).is_false()
	assert_bool(McpAuth.constant_time_equals("abc", "abcd")).is_false()
	assert_bool(McpAuth.constant_time_equals("", "")).is_true()
