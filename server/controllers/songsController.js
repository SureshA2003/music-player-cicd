
const db = require('../db');

exports.getSongs = (req, res) => {
    const query = 'SELECT * FROM songs';

    db.query(query, (err, results) => {
        if (err) {
            return res.status(500).json({
                error: err.message
            });
        }

        res.json(results);
    });
};
