import { Router } from 'express';
import * as ctrl from './controller.js';
import { requireAuth } from './middleware.js';

const router = Router();

function wrap(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
}

router.post('/register', wrap(ctrl.register));
router.get('/verify', wrap(ctrl.verifyEmail));
router.post('/verify', wrap(ctrl.verifyEmail));
router.post('/resend-verification', wrap(ctrl.resendVerification));
router.post('/login', wrap(ctrl.login));
router.get('/me', requireAuth, wrap(ctrl.me));
router.post('/forgot-password', wrap(ctrl.requestPasswordReset));
router.post('/verify-reset-code', wrap(ctrl.verifyResetCode));
router.post('/reset-password', wrap(ctrl.resetPassword));

export default router;
