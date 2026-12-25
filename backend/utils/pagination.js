const { ApiError } = require('../middlewares/errorHandler');

const MAX_PAGE_SIZE = 50;

/** Lit ?page= et ?size= (page à partir de 0, 1 à 50 éléments). */
function readPage(query, defaultSize = 20) {
  const read = (value, fallback) => (value === undefined ? fallback : /^\d{1,9}$/.test(value) ? Number(value) : NaN);
  const page = read(query.page, 0);
  const size = read(query.size, defaultSize);
  if (Number.isNaN(page) || !(size >= 1 && size <= MAX_PAGE_SIZE)) {
    throw new ApiError(400, 'INVALID_PARAMETER', `page >= 0 et size entre 1 et ${MAX_PAGE_SIZE}.`);
  }
  return { page, size, offset: page * size };
}

function pageOf(items, { page, size }, totalElements) {
  return { items, page, size, totalElements, totalPages: Math.ceil(totalElements / size) };
}

module.exports = { readPage, pageOf };
