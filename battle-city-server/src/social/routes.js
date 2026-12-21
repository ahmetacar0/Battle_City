import { Router } from 'express';
import * as ctrl from './controller.js';
import { requireAuth } from '../auth/middleware.js';

const router = Router();

function wrap(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
}

router.use(requireAuth);

router.get('/profile/:username', wrap(ctrl.getProfile));
router.patch('/profile', wrap(ctrl.updateProfile));
router.get('/users', wrap(ctrl.searchUsers));
router.get('/leaderboard', wrap(ctrl.getLeaderboard));

router.get('/friends', wrap(ctrl.listFriends));
router.get('/friends/requests', wrap(ctrl.listRequests));
router.post('/friends/request', wrap(ctrl.sendRequest));
router.post('/friends/respond', wrap(ctrl.respondRequest));
router.delete('/friends/:friendId', wrap(ctrl.removeFriend));

router.post('/invite', wrap(ctrl.inviteToGame));

export default router;
