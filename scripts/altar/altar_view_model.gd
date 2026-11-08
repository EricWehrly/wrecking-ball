class_name AltarViewModel
extends RefCounted
## Plain data the debug UI renders; carries no references into the domain model.
##
## bodies:     {id, name, selected}
## dimensions: {id, active}
## slots:      {index, key, type, resolved, chain: [{id, name, rank, state}], pool: [{id, name}]}
##             `state` is "in stock", "not in stock" or "empty"; `resolved` is the picked component id or "".
## rules:      {key, text, enabled}

var bodies: Array[Dictionary] = []
var dimensions: Array[Dictionary] = []
var slots: Array[Dictionary] = []
var rules: Array[Dictionary] = []
var resolved_text: String = ""
var stats_text: String = ""
var status: String = ""
var save_text: String = ""
var stock_count: int = 0
