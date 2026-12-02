import crypto from 'crypto';

import dbExports from '../../../models/index.js';

const { Vouchers } = dbExports;

const CATEGORIES = [
  'footwear',
  'bags',
  'electronics',
  'accessories',
  'clothing',
  'cosmetics',
  'health',
  'toys',
];

// Probabilitas voucher keluar
const DISCOUNT_WEIGHTS = [
  { discount: 5, weight: 32 }, 
  { discount: 10, weight: 32 },
  { discount: 15, weight: 14 },
  { discount: 20, weight: 16 },
  { discount: 50, weight: 6 }, 
];

const VALID_DAYS = 30;

const pickDiscount = () => {
  const total = DISCOUNT_WEIGHTS.reduce((sum, w) => sum + w.weight, 0);
  let r = crypto.randomInt(total);

  for (const w of DISCOUNT_WEIGHTS) {
    if (r < w.weight) return w.discount;
    r -= w.weight;
  }
};

const pickCategory = () => CATEGORIES[crypto.randomInt(CATEGORIES.length)];

// Batasan 1 hari 1x spin
const todayWIB = () =>
  new Date(Date.now() + 7 * 3600 * 1000).toISOString().slice(0, 10);

const serialize = (voucher) => {
  let status = voucher.status;

  if (status === 'unused' && voucher.expiresAt < new Date()) {
    status = 'expired';
  }

  return {
    id: voucher._id,
    code: voucher.code,
    discountPercent: voucher.discountPercent,
    category: voucher.category,
    status, 
    obtainedAt: voucher.obtainedAt,
    expiresAt: voucher.expiresAt,
    usedAt: voucher.usedAt,
  };
};

// Spinwheel
const spinVoucher = async (userId) => {
  const voucher = await Vouchers.create({
    userId,
    code: `VCR-${crypto.randomBytes(4).toString('hex').toUpperCase()}`,
    discountPercent: pickDiscount(),
    category: pickCategory(),
    spinDay: todayWIB(),
    expiresAt: new Date(Date.now() + VALID_DAYS * 24 * 3600 * 1000),
  });

  return serialize(voucher);
};

// Daftar voucher milik user
const getMyVouchers = async (userId, status) => {
  const vouchers = await Vouchers.find({ userId })
    .sort({ obtainedAt: -1 })
    .lean();

  const result = vouchers.map(serialize);

  return status ? result.filter((v) => v.status === status) : result;
};

const useVouchers = async (userId, ids) => {
  const uniqueIds = [...new Set(ids)];
  const filter = {
    _id: { $in: uniqueIds },
    userId,
    status: 'unused',
    expiresAt: { $gt: new Date() },
  };

  const count = await Vouchers.countDocuments(filter);
  if (count !== uniqueIds.length) {
    throw new Error('Voucher tidak valid atau sudah dipakai');
  }

  await Vouchers.updateMany(filter, {
    $set: { status: 'used', usedAt: new Date() },
  });
};

export { 
  spinVoucher, 
  getMyVouchers, 
  useVouchers
};