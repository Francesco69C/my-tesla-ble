package teslacrypto

import (
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/x509"
	"encoding/pem"
	"fmt"

	"github.com/teslamotors/vehicle-command/pkg/protocol/protobuf/vcsec"
	"google.golang.org/protobuf/proto"
)

func GeneratePrivateKeyPEM() (string, error) {
	priv, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		return "", err
	}
	der, err := x509.MarshalECPrivateKey(priv)
	if err != nil {
		return "", err
	}
	return string(pem.EncodeToMemory(&pem.Block{Type: "EC PRIVATE KEY", Bytes: der})), nil
}

func BuildAddKeyPayload(privKeyPEM string) ([]byte, error) {
	block, _ := pem.Decode([]byte(privKeyPEM))
	if block == nil {
		return nil, fmt.Errorf("clé PEM invalide")
	}
	priv, err := x509.ParseECPrivateKey(block.Bytes)
	if err != nil {
		return nil, err
	}
	pubBytes := elliptic.Marshal(elliptic.P256(), priv.PublicKey.X, priv.PublicKey.Y)

	msg := &vcsec.UnsignedMessage{
		SubMessage: &vcsec.UnsignedMessage_WhitelistOperation{
			WhitelistOperation: &vcsec.WhitelistOperation{
				SubMessage: &vcsec.WhitelistOperation_AddPublicKeyToWhitelist{
					AddPublicKeyToWhitelist: &vcsec.PublicKey{
						PublicKeyRaw: pubBytes,
					},
				},
			},
		},
	}
	return proto.Marshal(msg)
}

func BuildClosurePayload(target string) ([]byte, error) {
	req := &vcsec.ClosureMoveRequest{}
	open := vcsec.ClosureMoveType_E_CLOSURE_MOVE_TYPE_OPEN

	switch target {
	case "FL":
		req.FrontDriverDoor = open
	case "FR":
		req.FrontPassengerDoor = open
	case "RL":
		req.RearDriverDoor = open
	case "RR":
		req.RearPassengerDoor = open
	case "FRUNK":
		req.FrontTrunk = open
	case "TRUNK":
		req.RearTrunk = open
	case "CHARGE":
		req.ChargePort = open
	default:
		return nil, fmt.Errorf("cible inconnue: %s", target)
	}

	msg := &vcsec.UnsignedMessage{
		SubMessage: &vcsec.UnsignedMessage_ClosureMoveRequest{
			ClosureMoveRequest: req,
		},
	}
	return proto.Marshal(msg)
}
