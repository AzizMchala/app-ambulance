const sos = require('../services/sosService');
const fleet = require('../services/fleetService');
const { readPage } = require('../utils/pagination');

// Côté patient : le patient est toujours celui du jeton, aucun identifiant patient dans l'URL.
exports.availableAmbulances = async (req, res) => {
  res.set('Cache-Control', 'no-store').json(await fleet.availableForPatients());
};

exports.create = async (req, res) => {
  const { request, created } = await sos.create(req.user.id, req.body ?? {});
  if (created) res.status(201).location(`/api/sos/${request.id}`);
  res.json(request);
};

exports.list = async (req, res) => res.json(await sos.listMine(req.user.id, readPage(req.query)));
exports.get = async (req, res) => res.json(await sos.getMine(req.user.id, req.params.id));
exports.status = async (req, res) => res.json(await sos.statusOfMine(req.user.id, req.params.id));
exports.history = async (req, res) => res.json(await sos.historyOfMine(req.user.id, req.params.id));
exports.cancel = async (req, res) => res.json(await sos.cancelMine(req.user.id, req.params.id));

// Côté hôpital.
exports.queue = async (req, res) => res.json(await sos.listForResponder(req.query.status, readPage(req.query)));
exports.detail = async (req, res) => res.json(await sos.findForResponder(req.params.id));
exports.detailHistory = async (req, res) => res.json(await sos.historyForResponder(req.params.id));
exports.decide = async (req, res) => res.json(await sos.decide(req.user.id, req.params.id, req.body ?? {}));
