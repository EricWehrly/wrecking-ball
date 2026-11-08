class_name ProgressStore
extends RefCounted
## Saves and loads a `ProgressModel` as one toolkit persistence document.
##
## The toolkit envelope is JSON, so the codec's bytes travel as base64 inside
## the payload: `{"blob": "<base64>"}`. The document's own `schema_version`
## stays 1; layout changes are the codec's version byte, not the document's.

const DOC_TYPE := &"bog_progress"
const DOC_SCHEMA_VERSION := 1

var catalog: GunCatalog

var _service: PersistenceService
var _ref: PersistRef


## `doc_id` lets tooling (the altar debug scene) keep its own save beside the real one.
func _init(p_service: PersistenceService, p_catalog: GunCatalog, profile_slot: int = 0, doc_id: String = PersistRef.DEFAULT_DOC_ID) -> void:
	_service = p_service
	catalog = p_catalog
	_service.register_type(DocumentType.make(DOC_TYPE, DOC_SCHEMA_VERSION, PersistRef.Owner.PROFILE))
	_ref = _service.profiles.ref(profile_slot, DOC_TYPE, doc_id)


func save_model(model: ProgressModel, options: Dictionary = {}) -> PersistResult:
	var bytes := SaveCodec.encode(model.to_save_dict(), options)
	if bytes.is_empty():
		return PersistResult.fail(PersistResult.Kind.IO_ERROR, "progress does not fit the save layout")
	return await _service.save_document(_ref, {"blob": Marshalls.raw_to_base64(bytes)})


## A fresh model when nothing is stored. `error` is set when something is stored but unreadable.
func load_model() -> ProgressLoadResult:
	var result := ProgressLoadResult.new()
	result.model = ProgressModel.new(catalog)
	var read := await _service.load_document(_ref)
	if read.kind == PersistResult.Kind.NOT_FOUND:
		return result
	if not read.is_ok():
		result.error = "persistence: %s" % read.message
		return result
	var payload: Variant = read.payload
	if not payload is Dictionary or not (payload as Dictionary).get("blob") is String:
		result.error = "document has no save blob"
		return result
	var decoded := SaveCodec.decode(Marshalls.base64_to_raw(payload["blob"]))
	if not decoded.is_ok():
		result.error = decoded.message
		return result
	result.found = true
	result.model = ProgressModel.from_save_dict(decoded.data, catalog)
	return result
