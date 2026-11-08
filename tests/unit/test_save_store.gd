extends GutTest

var catalog: GunCatalog
var service: PersistenceService
var store: ProgressStore


func before_each() -> void:
	catalog = AltarFixtures.placeholder()
	service = PersistenceService.new(MemoryBackend.new())
	store = ProgressStore.new(service, catalog)


func after_each() -> void:
	service.shutdown()
	EventBus.reset()


func test_first_run_loads_an_empty_model() -> void:
	var loaded := await store.load_model()
	assert_false(loaded.found)
	assert_eq(loaded.error, "")
	assert_eq(loaded.model.unlocked_ids().size(), 0)


func test_save_then_load_round_trips_through_the_persistence_service() -> void:
	var model := AltarFixtures.full_progress(catalog)
	var saved := await store.save_model(model)
	assert_true(saved.is_ok(), saved.message)
	var loaded := await store.load_model()
	assert_true(loaded.found, loaded.error)
	assert_eq(loaded.model.unlocked_ids(), model.unlocked_ids())
	assert_true(loaded.model.preferences_for(&"rifle").equals(model.preferences_for(&"rifle")))
	assert_eq(loaded.model.dimension_state, model.dimension_state)


func test_a_second_store_on_the_same_backend_sees_the_save() -> void:
	await store.save_model(AltarFixtures.full_progress(catalog))
	var other_service := PersistenceService.new(service.backend)
	var other := ProgressStore.new(other_service, catalog)
	var loaded := await other.load_model()
	other_service.shutdown()
	assert_true(loaded.found, loaded.error)


func test_damaged_blob_is_reported_and_leaves_a_fresh_model() -> void:
	var ref := service.profiles.ref(0, ProgressStore.DOC_TYPE)
	await service.save_document(ref, {"blob": Marshalls.raw_to_base64(PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8]))})
	var loaded := await store.load_model()
	assert_false(loaded.found)
	assert_ne(loaded.error, "")
	assert_eq(loaded.model.unlocked_ids().size(), 0)


func test_document_without_a_blob_is_reported() -> void:
	var ref := service.profiles.ref(0, ProgressStore.DOC_TYPE)
	await service.save_document(ref, {"something": "else"})
	var loaded := await store.load_model()
	assert_ne(loaded.error, "")


func test_unencodable_progress_is_refused_without_writing() -> void:
	var model := ProgressModel.new(catalog)
	model.dimension_state = {"bad": Vector3.ONE}
	var saved := await store.save_model(model)
	assert_push_error("does not fit")
	assert_false(saved.is_ok())
	var loaded := await store.load_model()
	assert_false(loaded.found)


func test_profiles_are_kept_apart() -> void:
	service.profiles.assign(1, "second")
	var second := ProgressStore.new(service, catalog, 1)
	var model := ProgressModel.new(catalog)
	model.unlock_component(&"barrel_long")
	await second.save_model(model)
	assert_false((await store.load_model()).found)
	assert_true((await second.load_model()).found)
