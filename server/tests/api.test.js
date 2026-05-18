const request = require('supertest');

// Mock the DB module before requiring the app
jest.mock('../db', () => ({
    query: jest.fn((sql, cb) => cb(null, [
        { id: 1, title: 'Love Story', artist: 'Taylor Swift',
          src: 'assets/songs/music/Taylor-Swift-Love-Story.mp3',
          cover: 'assets/images/images/lover_image.jpg' }
    ]))
}));

const app = require('../server');

describe('Music Player API', () => {

    test('GET /health returns 200', async () => {
        const res = await request(app).get('/health');
        expect(res.statusCode).toBe(200);
        expect(res.body.status).toBe('ok');
    });

    test('GET /songs returns song array', async () => {
        const res = await request(app).get('/songs');
        expect(res.statusCode).toBe(200);
        expect(Array.isArray(res.body)).toBe(true);
        expect(res.body[0]).toHaveProperty('title');
        expect(res.body[0]).toHaveProperty('artist');
    });
});
